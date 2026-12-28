"""Read exported formulas and check the expected Maple names in small batches."""

import json
import re
import subprocess
import tempfile
from pathlib import Path

from check_bank import BANK, export, verify
from maple import LIB, MAPLE


def run(lines):
    body = (
        "\n".join(
            [
                "kernelopts(numcpus=1):",
                f'currentdir("{LIB}"): read "HyperlogProcedures":',
                *lines,
                'printf("FINISHED\\n"):',
                "quit:",
            ]
        )
        + "\n"
    )
    s = subprocess.run(
        ["timeout", "-k", "5", "480", str(MAPLE), "-q"], input=body, text=True, capture_output=True
    )
    log = s.stdout + s.stderr
    if (
        s.returncode
        or "FINISHED" not in log
        or re.search("Error,|syntax error|unexpected end of input", log)
    ):
        raise RuntimeError(log[-1400:])


def check(p):
    entries = json.loads((BANK / "catalogue.json").read_text())["entries"]
    programs = {e["index"]: e for e in entries}
    for i in range(0, len(entries), 12):
        lines = []
        for obj in entries[i : i + 12]:
            lines.extend(
                [
                    f"""read "{p / obj["program"]}":""",
                    f"""if not assigned('{obj["expression"]}') then error "Missing I{obj["index"]}" end if:""",
                ]
            )
        run(lines)
        print("Maple source checks", min(i + 12, len(entries)), flush=True)
    # gf_I53 is a bare expression. The I231 helper expects its parent to be loaded.
    run(
        [
            f'read "{p / "fourloopI26.mpl"}":',
            f'read "{p / "fourloopI29.mpl"}":',
            f"""G53:=Convert(({(p / "gf_I53.mpl").read_text().strip()}),i,[z,zz]):""",
            f"""read "{p / programs[231]["program"]}":""",
            f'read "{p / "I231_eval_helpers.mpl"}":',
            'if not type(I231EuclideanEval,procedure) then error "I231 helper" end if:',
        ]
    )
    print("Helper checks passed")


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run without -O")
    with tempfile.TemporaryDirectory() as tmp:
        directory = Path(tmp) / "maple"
        export(directory, verify())
        check(directory)
