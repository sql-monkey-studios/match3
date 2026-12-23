# usage: python analyze.py sim_plain.txt sim_light.txt
import sys, statistics as st
D = {}
for path in sys.argv[1:]:
    for line in open(path, encoding='utf-8', errors='replace'):
        if line.startswith('C|'):
            _, kind, ante, typ, prog, old, new = line.strip().split('|')
            D.setdefault((typ, kind, int(ante)), []).append((int(prog), int(old), int(new)))
print('Gold challenge after 16 swaps: old target -> new target, median progress, % of games meeting old / new')
for (typ, kind, ante), rows in sorted(D.items()):
    old, new = rows[0][1], rows[0][2]
    med = st.median([r[0] for r in rows])
    met = lambda i: 100 * sum(r[0] >= r[i] for r in rows) // len(rows)
    print(f'{typ:17} {kind:5} ante {ante}: {old:>5} -> {new:>5}  median {med:>7.1f}  met {met(1):>3}% -> {met(2):>3}%  n={len(rows)}')
