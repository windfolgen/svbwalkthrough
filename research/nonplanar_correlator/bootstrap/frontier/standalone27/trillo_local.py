"""Generate and run independent Trillo Euclidean Monte Carlo benchmarks for any 4-loop basis integral."""
import json, math, subprocess, sys
from itertools import combinations
from pathlib import Path

D = Path(__file__).resolve().parents[3]
OUT = Path(__file__).resolve().parent / 'results'
OUT.mkdir(parents=True, exist_ok=True)
BASIS = {b['id']: b['exps'] for b in json.loads((D / 'sources/basis.json').read_text())}
EDGES = list(combinations(range(1, 9), 2))

def make_trillo_config(idx, u_val, v_val, samples=400000):
    """Build Trillo v0 config for normalized conformal integral s13*s24 * I_idx at (u,v)."""
    ex = dict(zip(EDGES, BASIS[idx]))
    # Normalization of all basis formulas is s13*s24 * prod s_ij^e_ij
    ex[(1, 3)] += 1; ex[(2, 4)] += 1
    # Standard Euclidean gauge: s13=1, s24=1, s34=1, s23=1, s12=u, s14=v -> half-squared distances in momenta matrix:
    # Note trillo_I98.json used: s12=u, s13=1, s14=1, s23=v, s24=1, s34=1 (same u=s12*s34/(s13*s24), v=s14*s23/(s13*s24)!)
    # Let's check exact s_ij matrix with s12=u, s23=v, s13=s14=s24=s34=1:
    s_ext = {(1, 2): u_val, (2, 3): v_val, (1, 3): 1.0, (1, 4): 1.0, (2, 4): 1.0, (3, 4): 1.0}
    ext_coeff = 1.0
    mgraph = []
    powers = []
    for (a, b), e in sorted(ex.items(), key=lambda kv: (kv[1] > 0, kv[0])):
        if e == 0: continue
        if a <= 4 and b <= 4:
            ext_coeff *= s_ext[(a, b)] ** e
        else:
            # Trillo expects propagator powers a_e = -e (positive for denominator, negative for numerator)
            mgraph.append([a - 1, b - 1])
            powers.append(-e)
    deg = sum(powers) - 8  # sum a_e - 2L with L=4
    assert deg >= 1, (idx, deg)
    gamma_mult = math.factorial(deg - 1)
    momenta = [
        [0.0, u_val / 2.0, 0.5, 0.5],
        [u_val / 2.0, 0.0, v_val / 2.0, 0.5],
        [0.5, v_val / 2.0, 0.0, 0.5],
        [0.5, 0.5, 0.5, 0.0],
    ]
    cfg = {
        'version': 'v0',
        'momentum_graph': mgraph,
        'integrand': [[powers, ext_coeff]],
        'dimension': 4,
        'momenta': momenta,
        'masses': [0] * len(mgraph),
        'epsilon_terms': 1,
        'samples': samples,
    }
    return cfg, gamma_mult

def run_trillo(idx, points=((0.3, 0.4), (0.6, 0.3)), samples=250000, threads=2, timeout=900):
    out_file = OUT / f'I{idx}_trillo.json'
    if out_file.exists():
        return json.loads(out_file.read_text())
    recs = []
    for u_val, v_val in points:
        cfg, gm = make_trillo_config(idx, u_val, v_val, samples=samples)
        proc = subprocess.run(
            ['/home/ana/trillo/export_trillo/trillo.sh', '--threads', str(threads), '--seed', '261127'],
            cwd='/home/ana/trillo/export_trillo',
            input=json.dumps(cfg),
            text=True, capture_output=True, timeout=timeout
        )
        assert proc.returncode == 0, proc.stderr[-500:]
        res = json.loads(proc.stdout)
        val = gm * res['epsilon_terms'][0][0][0]
        err = gm * res['epsilon_terms'][0][1][0]
        recs.append(dict(u=u_val, v=v_val, gamma_multiplier=gm, value=val, error=err, samples=samples))
    out_file.write_text(json.dumps(dict(index=idx, points=recs), indent=1) + '\n')
    return dict(index=idx, points=recs)

if __name__ == '__main__':
    # Self-verify against stored trillo_I98.json and trillo_I66.json!
    c98, gm98 = make_trillo_config(98, 0.3, 0.4, samples=200000)
    ref98 = json.loads(Path('/home/ana/Documents/svbwalkthrough/research/optimization_2026_09_26/trillo_I98.json').read_text())
    assert gm98 == 6 and c98['integrand'][0][1] == ref98['integrand'][0][1], (gm98, c98['integrand'][0][1], ref98['integrand'][0][1])
    assert sorted(zip(map(tuple, c98['momentum_graph']), c98['integrand'][0][0])) == sorted(zip(map(tuple, ref98['momentum_graph']), ref98['integrand'][0][0]))
    print('Self-check vs trillo_I98.json: EXACT MATCH!')
    for arg in sys.argv[1:]:
        r = run_trillo(int(arg))
        print(f"I{r['index']}:", [(p['u'], p['v'], round(p['value'], 5), round(p['error'], 5)) for p in r['points']], flush=True)
