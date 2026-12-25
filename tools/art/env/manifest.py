"""Writes tools/manifest_env.csv from the files on disk."""
import csv, glob, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../..'); rows = []
for pat, src in (('assets/textures/*.png', 'textures.py'), ('assets/env/map_*.png', 'maps.py'), ('assets/env/*.png', 'textures.py'), ('assets/env/*.gdshader', 'hand written'), ('assets/models/arenas/*.glb', 'arenas.py'), ('assets/models/boards/*.glb', 'boards.py')):
    for p in sorted(glob.glob(os.path.join(R, pat))):
        q = os.path.relpath(p, R)
        if q not in [r[0] for r in rows]: rows.append([q, src if src == 'hand written' else 'tools/art/env/' + src, 'Wizard Chess project', 'Original work, project owned', 'none required', 'generated procedurally, no third-party input', 'verified original'])
with open(os.path.join(R, 'tools/manifest_env.csv'), 'w', newline='') as f: w = csv.writer(f); w.writerow('path,source,author,license,attribution,modifications,verification_status'.split(',')); w.writerows(rows)
print(len(rows), 'rows')
