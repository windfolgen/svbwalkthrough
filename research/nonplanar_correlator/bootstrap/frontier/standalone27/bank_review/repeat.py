"""Fresh direct graph measurements at benchmarks flagged in the bank or audit notes."""

import hashlib
import json
import math
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent))
from trillo_local import make_trillo_config

EXE = Path(os.environ.get("TRILLO", "/home/ana/trillo/export_trillo/trillo.sh")).resolve()


def measure(i, k, N, run):
    q = json.load(open(ROOT.parents[3] / f"build/full_solutions/I{i}_summary.json"))
    row = q["evals"][k]
    x, y = row["u"], row["v"]
    target = row.get(f"I{i}_total", row.get("real"))
    assert target > 0 and abs((target - row["trillo"]) / row["trillo_err"] - row["z_score"]) < 1e-5
    cfg, gm = make_trillo_config(i, x, y, samples=N)
    seed = 28120000 + i * 100 + k * 10 + run
    out = ROOT / f"work/mc/{i}-{k}-{N}-{run}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    request = json.dumps(cfg)
    key = hashlib.sha256(request.encode()).hexdigest()
    if out.is_file():
        j = json.load(out.open())
        assert j["config_sha256"] == key and j["seed"] == seed and j["target"] == target
        return j
    t = time.monotonic()
    proc = subprocess.run(
        ["timeout", "-k", "5", "1500", str(EXE), "--threads", "5", "--seed", str(seed)],
        input=request,
        text=True,
        capture_output=True,
        check=True,
        cwd=EXE.parent,
    )
    val = json.loads(proc.stdout)["epsilon_terms"][0]
    avg, err = gm * val[0][0], gm * val[1][0]
    assert math.isfinite(avg) and math.isfinite(err) and err > 0
    data = dict(
        index=i,
        point=k,
        u=x,
        v=y,
        target=target,
        seed=seed,
        samples=N,
        multiplier=gm,
        mean=avg,
        error=err,
        signed_errors=(target - avg) / err,
        config_sha256=key,
    )
    print(
        "REPLAY",
        i,
        k,
        N,
        seed,
        avg,
        err,
        "deviation",
        data["signed_errors"],
        "elapsed",
        round(time.monotonic() - t, 1),
        flush=True,
    )
    with out.open("x") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    return data


if __name__ == "__main__":
    for spec in sys.argv[1:]:
        measure(*map(int, spec.split(",")))
