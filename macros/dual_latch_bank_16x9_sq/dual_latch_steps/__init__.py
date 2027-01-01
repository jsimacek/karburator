"""LibreLane plugin steps for user-supplied OpenROAD pre-routing hooks (Python OdbpyStep & Tcl)."""

from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Tuple, Union

from librelane.config import Variable
from librelane.state import DesignFormat, State
from librelane.steps import Odb, OpenROAD, Step


@Step.factory.register()
class PreRouteOdbPy(Odb.OdbpyStep):
    id = "Karburator.PreRouteOdbPy"
    name = "Run Pre-Route OpenROAD Python Hook"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB, DesignFormat.DEF]

    config_vars = Odb.OdbpyStep.config_vars + [
        Variable(
            "PRE_ROUTE_PY",
            List[Path],
            "Path to OpenROAD Python (odb) script to execute after placement and before global routing.",
        ),
    ]

    def get_script_path(self) -> str:
        val = self.config["PRE_ROUTE_PY"]
        return str(val[0] if isinstance(val, (list, tuple)) else val)


@Step.factory.register()
class PreRouteTcl(OpenROAD.OpenROADStep):
    id = "Karburator.PreRouteTcl"
    name = "Run Pre-Route OpenROAD Tcl Hook"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB, DesignFormat.DEF]

    config_vars = OpenROAD.OpenROADStep.config_vars + [
        Variable(
            "PRE_ROUTE_TCL",
            List[Path],
            "Path(s) to OpenROAD Tcl script(s) to source after placement and before global routing.",
        ),
    ]

    def get_script_path(self) -> str:
        tcl_paths = self.config["PRE_ROUTE_TCL"]
        if not isinstance(tcl_paths, (list, tuple)):
            tcl_paths = [tcl_paths]
        wrapper = Path(self.step_dir) / "run_pre_route_tcl.tcl"
        lines = [
            "source $::env(SCRIPTS_DIR)/openroad/common/io.tcl",
            "read_current_odb",
            *[f"source {p}" for p in tcl_paths],
            "write_views",
            "",
        ]
        wrapper.write_text("\n".join(lines))
        return str(wrapper)

    def run(self, state_in: State, **kwargs) -> Tuple[dict, dict]:
        return super().run(state_in, **kwargs)


@dataclass
class MacroPinExtend:
    instance_substr: str = ""
    pin_y_min_um: float = 0.0
    to_y_um: float = 0.0
    overlap_um: float = 0.5


@dataclass
class PgStrap:
    net: str
    layer: str
    box: Optional[str] = None
    extend_macro_pins: Optional[MacroPinExtend] = None
    connect_layer: Optional[str] = None
    via_name: Optional[str] = None
    expose_bpin: bool = False
    reason: str = ""


@Step.factory.register()
class AddPgStraps(Odb.OdbpyStep):
    id = "Karburator.AddPgStraps"
    name = "Add PG Straps"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB, DesignFormat.DEF]

    config_vars = Odb.OdbpyStep.config_vars + [
        Variable(
            "PG_STRAPS",
            List[PgStrap],
            "List of declarative PG strap entries ('box' rectangles or 'extend_macro_pins' tabs).",
            default=[],
        ),
    ]

    def get_script_path(self) -> str:
        repo_root = Path(__file__).resolve().parents[3]
        return str(repo_root / "scripts" / "add_pg_straps.py")


@dataclass
class SpacerSides:
    left: float = 0.0
    right: float = 0.0
    top: float = 0.0
    bottom: float = 0.0


@dataclass
class SpacerZone:
    macro: Optional[str] = None
    box: Optional[str] = None
    extent_um: Optional[SpacerSides] = None
    macro_halo_um: Optional[SpacerSides] = None
    width_um: float = 2.88
    height_um: float = 3.78
    dx_um: float = 24.0
    dy_um: float = 18.9
    stagger: bool = True
    site_um: Optional[float] = None


@dataclass
class SpacerGrid:
    zones: Optional[List[SpacerZone]] = None
    dx_um: Optional[float] = None
    dy_um: Optional[float] = None
    width_um: Optional[float] = None
    height_um: Optional[float] = None
    stagger: Optional[bool] = None
    edge_margin_um: Optional[float] = None
    bottom_margin_um: Optional[float] = None
    top_margin_um: Optional[float] = None
    macro_margin_x_um: Optional[float] = None
    macro_margin_y_um: Optional[float] = None
    macro_halo_um: Optional[SpacerSides] = None
    site_um: Optional[float] = None


@Step.factory.register()
class AddPlacementBlockages(Odb.OdbpyStep):
    id = "Karburator.AddPlacementBlockages"
    name = "Add Placement Blockages"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB, DesignFormat.DEF]

    config_vars = Odb.OdbpyStep.config_vars + [
        Variable(
            "PLACEMENT_BLOCKAGES",
            List[Union[str, Dict[str, str]]],
            'List of placement blockage boxes as "x0 y0 x1 y1" strings or {"box": "x0 y0 x1 y1", "reason": "..."} objects in um.',
            default=[],
        ),
        Variable(
            "SPACER_GRID",
            Optional[SpacerGrid],
            "Optional generic staggered spacer-grid blockage config (flat global keys and/or self-contained 'zones' list of macro/box entries).",
            default=None,
        ),
    ]

    def get_script_path(self) -> str:
        repo_root = Path(__file__).resolve().parents[3]
        return str(repo_root / "scripts" / "add_placement_blockages.py")


@Step.factory.register()
class PostPdnOdbPy(Odb.OdbpyStep):
    id = "Karburator.PostPdnOdbPy"
    name = "Run Post-PDN OpenROAD Python Hook"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB, DesignFormat.DEF]

    config_vars = Odb.OdbpyStep.config_vars + [
        Variable(
            "POST_PDN_PY",
            List[Path],
            "Path to OpenROAD Python (odb) script to execute after OpenROAD.GeneratePDN.",
        ),
    ]

    def get_script_path(self) -> str:
        val = self.config["POST_PDN_PY"]
        return str(val[0] if isinstance(val, (list, tuple)) else val)


@Step.factory.register()
class GeneratePDNDeferredCheck(OpenROAD.GeneratePDN):
    id = "Karburator.GeneratePDN"
    name = "Generate PDN (Defer Grid Check)"

    def get_script_path(self) -> str:
        orig_script = super().get_script_path()
        wrapper = Path(self.step_dir) / "pdn_no_check.tcl"
        wrapper.write_text(
            "proc check_power_grid {args} {\n"
            '  puts "INFO: Deferring check_power_grid until Karburator.CheckPowerGrid (after PostPdnOdbPy)."\n'
            "}\n"
            f"source {orig_script}\n"
        )
        return str(wrapper)


@Step.factory.register()
class CheckPowerGrid(OpenROAD.OpenROADStep):
    id = "Karburator.CheckPowerGrid"
    name = "Re-check Power Grid Connectivity"

    inputs = [DesignFormat.ODB]
    outputs = []

    def get_script_path(self) -> str:
        wrapper = Path(self.step_dir) / "check_power_grid.tcl"
        vdd = self.config["VDD_PIN"]
        gnd = self.config["GND_PIN"]
        lines = [
            "source $::env(SCRIPTS_DIR)/openroad/common/io.tcl",
            "read_current_odb",
            f"foreach n [list {vdd} {gnd}] {{",
            "  set rpt [file join $::env(STEP_DIR) \"psm_${n}.rpt\"]",
            "  set err_cnt 0",
            "  if {[catch {check_power_grid -net $n -error_file $rpt} err]} {",
            "    puts \"WARNING: Grid check for $n failed: $err\"",
            "  }",
            "}",
            "",
        ]
        wrapper.write_text("\n".join(lines))
        return str(wrapper)

    def run(self, state_in: State, **kwargs) -> Tuple[dict, dict]:
        views_updates, metrics_updates = super().run(state_in, **kwargs)
        import json

        metrics_updates = dict(metrics_updates)
        total = 0
        for net in (self.config["VDD_PIN"], self.config["GND_PIN"]):
            rpt = Path(self.step_dir) / f"psm_{net}.rpt"
            cnt = 0
            if rpt.is_file():
                try:
                    data = json.loads(rpt.read_text())
                    if isinstance(data, list):
                        cnt = len(data)
                    elif isinstance(data, dict):
                        cnt = sum(len(v) for v in data.values() if isinstance(v, list))
                except Exception:
                    cnt = sum(1 for line in rpt.read_text().splitlines() if line.strip())
            metrics_updates[f"design__power_grid_violation__count__net:{net}"] = cnt
            total += cnt
        metrics_updates["design__power_grid_violation__count"] = total
        return views_updates, metrics_updates


@dataclass
class MacroLayerObs:
    master: str
    layers: List[str] = field(default_factory=list)
    include_pg_pins: bool = True
    margin_um: Optional[float] = None  # None/null = auto (layer pitch); 0.0 = literally zero
    merge_gap_um: float = 0.50


@Step.factory.register()
class AddMacroLayerObs(Odb.OdbpyStep):
    id = "Karburator.AddMacroLayerObs"
    name = "Add Macro Layer Obstructions"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB, DesignFormat.DEF]

    config_vars = Odb.OdbpyStep.config_vars + [
        Variable(
            "MACRO_LAYER_OBS",
            List[MacroLayerObs],
            "List of macro layer obstruction rules (margin_um: null/omitted = auto layer pitch, 0.0 = zero).",
            default=[],
        ),
    ]

    def get_script_path(self) -> str:
        repo_root = Path(__file__).resolve().parents[3]
        return str(repo_root / "scripts" / "add_macro_layer_obs.py")


@Step.factory.register()
class RemoveMacroLayerObs(Odb.OdbpyStep):
    id = "Karburator.RemoveMacroLayerObs"
    name = "Remove Macro Layer Obstructions"

    inputs = [DesignFormat.ODB]
    outputs = [DesignFormat.ODB, DesignFormat.DEF]

    config_vars = Odb.OdbpyStep.config_vars + [
        Variable(
            "MACRO_LAYER_OBS",
            List[MacroLayerObs],
            "List of macro layer obstruction rules to remove post-DRT.",
            default=[],
        ),
    ]

    def get_script_path(self) -> str:
        repo_root = Path(__file__).resolve().parents[3]
        return str(repo_root / "scripts" / "remove_macro_layer_obs.py")
