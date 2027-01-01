"""LibreLane plugin step: run user-supplied OpenROAD Tcl pre-routing hook before global routing."""
from __future__ import annotations

from pathlib import Path
from typing import List, Tuple

from librelane.config import Variable
from librelane.state import DesignFormat, State
from librelane.steps import OpenROAD, Step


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
