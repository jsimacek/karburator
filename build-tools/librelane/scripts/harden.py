#!/usr/bin/env python3
"""Unified LibreLane hardening launcher for karburator (replaces per-macro harden.sh scripts).

Examples:
    ./scripts/harden.py core_pair --tag core_pair_v28
    ./scripts/harden.py top_macro --tag top_macro_v3 --to OpenROAD.DetailedRouting
    ./scripts/harden.py dual_latch_bank_16x9_sq --tag dual_latch_bank_16x9_sq_v7
    ./scripts/harden.py top --tag wokwi_no_tm1_v9
    ./scripts/harden.py --config path/to/config.json --tag my_run --dry-run
"""
from __future__ import annotations

import argparse
import json
import os
import shlex
import subprocess
import sys
from pathlib import Path
from typing import List, Optional

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_PDK = "ihp-sg13cmos5l"
DEFAULT_IMAGE = os.environ.get("LIBRELANE_IMAGE", "ghcr.io/librelane/librelane:3.1.0rc1")
PLUGIN_DIR = REPO_ROOT / "macros" / "dual_latch_bank_16x9_sq"


def resolve_config(target: Optional[str], config_arg: Optional[str]) -> tuple[Path, bool]:
    if config_arg:
        cfg = Path(config_arg)
        if not cfg.is_absolute():
            cfg = REPO_ROOT / cfg
        return cfg.resolve(), (cfg.resolve() == (REPO_ROOT / "src" / "config.json").resolve())
    if not target or target == "top":
        return (REPO_ROOT / "src" / "config.json").resolve(), True
    macro_cfg = REPO_ROOT / "macros" / target / "config.json"
    if not macro_cfg.is_file():
        sys.exit(f"Error: unknown target '{target}' (missing {macro_cfg})")
    return macro_cfg.resolve(), False


def merge_user_config(base_cfg: Path) -> Path:
    user_cfg = base_cfg.parent / "user_config.json"
    if not user_cfg.is_file():
        return base_cfg
    merged_cfg = base_cfg.parent / "config_merged.json"
    with base_cfg.open() as f:
        data = json.load(f)
    with user_cfg.open() as f:
        data.update(json.load(f))
    with merged_cfg.open("w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    return merged_cfg


def needs_karburator_plugin(cfg_path: Path) -> bool:
    return "Karburator." in cfg_path.read_text()


def build_command(
    *,
    run_cfg: Path,
    tag: str,
    pdk: str,
    image: str,
    is_top: bool,
    from_step: Optional[str],
    to_step: Optional[str],
    extra_args: List[str],
) -> List[str]:
    run_dir = Path("runs") / tag
    rel_cfg = str(run_cfg.relative_to(REPO_ROOT)) if run_cfg.is_relative_to(REPO_ROOT) else str(run_cfg)

    ll_args = ["--pdk", pdk, "--run-tag", tag, "--force-run-dir", str(run_dir)]
    if from_step:
        ll_args += ["--from", from_step]
    if to_step:
        ll_args += ["--to", to_step]
    ll_args += extra_args
    ll_args.append(rel_cfg)

    if is_top:
        return [sys.executable, "-m", "librelane", "--dockerized", *ll_args]

    home = str(Path.home())
    pdk_root = os.environ.get("PDK_ROOT", f"{home}/.ciel")
    cmd = [
        "docker",
        "run",
        "--rm",
    ]
    if sys.stdin.isatty() and sys.stdout.isatty():
        cmd += ["-i", "-t"]
    cmd += [
        "--user",
        f"{os.getuid()}:{os.getgid()}",
        "-v",
        f"{home}:{home}",
        "-e",
        f"PDK_ROOT={pdk_root}",
    ]
    if needs_karburator_plugin(run_cfg):
        cmd += [
            "-e",
            f"PYTHONPATH={PLUGIN_DIR}",
            "-w",
            str(REPO_ROOT),
            image,
            "python3",
            "-c",
            "import sys, dual_latch_steps; from librelane.__main__ import cli; "
            'sys.argv = ["librelane", *sys.argv[1:]]; cli()',
            *ll_args,
        ]
    else:
        cmd += [
            "-w",
            str(REPO_ROOT),
            image,
            "python3",
            "-m",
            "librelane",
            *ll_args,
        ]
    return cmd


def maybe_run_tt_precheck(tag: str, pdk: str, dry_run: bool) -> None:
    run_dir = REPO_ROOT / "runs" / tag
    gds = run_dir / "final" / "gds" / "tt_um_karburator.gds"
    if not gds.is_file():
        return
    precheck_dir = run_dir / "precheck"
    precheck_dir.mkdir(parents=True, exist_ok=True)
    for src_rel, dst_name in (
        ("final/gds/tt_um_karburator.gds", "tt_um_karburator.gds"),
        ("final/lef/tt_um_karburator.lef", "tt_um_karburator.lef"),
        ("final/nl/tt_um_karburator.nl.v", "tt_um_karburator.v"),
    ):
        dst = precheck_dir / dst_name
        if dst.is_symlink() or dst.exists():
            dst.unlink()
        dst.symlink_to(run_dir / src_rel)

    pdk_root = os.environ.get("PDK_ROOT", "")
    if not pdk_root:
        synth_cfg = run_dir / "06-yosys-synthesis" / "config.json"
        if synth_cfg.is_file():
            pdk_root = json.loads(synth_cfg.read_text()).get("PDK_ROOT", "")
    if not pdk_root:
        sys.exit(
            f"Error: PDK_ROOT is not set and could not be read from {run_dir}/06-yosys-synthesis/config.json"
        )

    cmd = [
        sys.executable,
        "precheck.py",
        "--gds",
        str(precheck_dir / "tt_um_karburator.gds"),
        "--tech",
        pdk,
    ]
    print("Running TT precheck:", shlex.join(cmd))
    if not dry_run:
        env = dict(os.environ, PDK_ROOT=pdk_root)
        subprocess.run(cmd, cwd=REPO_ROOT / "tt" / "precheck", env=env, check=True)


def main() -> None:
    ap = argparse.ArgumentParser(description="Unified LibreLane hardening launcher for karburator.")
    ap.add_argument(
        "target",
        nargs="?",
        help="Macro directory under macros/ (e.g. core_pair, top_macro, dual_latch_bank_16x9_sq) or 'top'.",
    )
    ap.add_argument("--config", help="Explicit path to config.json (overrides target).")
    ap.add_argument("--tag", required=True, help="Run tag (output dir: runs/<tag>).")
    ap.add_argument("--pdk", default=DEFAULT_PDK)
    ap.add_argument("--image", default=DEFAULT_IMAGE)
    ap.add_argument("--from", dest="from_step")
    ap.add_argument("--to", dest="to_step")
    ap.add_argument("--skip-precheck", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    args, extra = ap.parse_known_args()
    if extra and extra[0] == "--":
        extra = extra[1:]

    base_cfg, is_top = resolve_config(args.target, args.config)
    run_cfg = merge_user_config(base_cfg)

    run_dir = REPO_ROOT / "runs" / args.tag
    if not args.dry_run:
        run_dir.mkdir(parents=True, exist_ok=True)

    cmd = build_command(
        run_cfg=run_cfg,
        tag=args.tag,
        pdk=args.pdk,
        image=args.image,
        is_top=is_top,
        from_step=args.from_step,
        to_step=args.to_step,
        extra_args=extra,
    )
    print(f"Target: {base_cfg} -> {run_dir}")
    print("Command:", shlex.join(cmd))
    if args.dry_run:
        return

    subprocess.run(cmd, cwd=REPO_ROOT, check=True)
    if is_top and not args.skip_precheck and not args.to_step:
        maybe_run_tt_precheck(args.tag, args.pdk, dry_run=args.dry_run)


if __name__ == "__main__":
    main()
