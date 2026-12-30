#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMG="${LIBRELANE_IMG:-ghcr.io/librelane/librelane:3.1.0rc1}"

for mod in qspi_cdc_fifo circ_buf_pair hs_phy core eth10b_tx pin_crossbar core_pair; do
  echo "=== Formal proof: $mod ==="
  docker run --rm -v "$ROOT/$mod:$ROOT/$mod" -w "$ROOT/$mod" "$IMG" sby -f "$mod.sby" | grep -E "Property proved|DONE \(|Proved output|FAIL|ERROR"
done
echo "ALL FORMAL PROOFS PASSED."
