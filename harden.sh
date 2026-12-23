#!/usr/bin/env bash
set -euo pipefail

cd "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RUN_TAG="wokwi_no_tm1"
PDK="ihp-sg13cmos5l"
FROM_STEP=""
TO_STEP=""
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        --from) FROM_STEP="$2"; shift 2 ;;
        --to)   TO_STEP="$2"; shift 2 ;;
        --tag)  RUN_TAG="$2"; shift 2 ;;
        -h|--help)
            echo "Usage: ./harden.sh [--from STEP] [--to STEP] [--tag NAME] [-- extra librelane args]"
            exit 0
            ;;
        *) EXTRA_ARGS+=("$1"); shift ;;
    esac
done

# Merge config.json + user_config.json -> config_merged.json (same as tt_tool.py)
python3 - <<'PY'
import json
with open("src/config.json") as f:
    cfg = json.load(f)
with open("src/user_config.json") as f:
    cfg.update(json.load(f))
with open("src/config_merged.json", "w") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
PY

mkdir -p "runs/$RUN_TAG"

CMD=(python3 -m librelane --dockerized --pdk "$PDK" --run-tag "$RUN_TAG" --force-run-dir "runs/$RUN_TAG")
[[ -n "$FROM_STEP" ]] && CMD+=(--from "$FROM_STEP")
[[ -n "$TO_STEP" ]]   && CMD+=(--to "$TO_STEP")
if [[ ${#EXTRA_ARGS[@]} -gt 0 ]]; then
    CMD+=("${EXTRA_ARGS[@]}")
fi
CMD+=(src/config_merged.json)

echo "Running: ${CMD[*]}"
exec "${CMD[@]}"
