#!/usr/bin/env python3
"""Project rules a compiler does not check.
1. A ternary choosing between two script classes corrupts memory in Godot 4.3, 4.4.1 and 4.5.1 (reproduced 2026-12-25).
2. tr() keys used in code exist in every language, with text and matching placeholders.
3. Every shipped asset has a licence row in assets/manifest.csv."""
import csv,glob,os,re,sys
os.chdir(os.path.dirname(os.path.abspath(__file__))+'/..'); bad=[]
src=[p for p in glob.glob('**/*.gd',recursive=True) if not p.startswith(('.godot','build'))]
classes=set(re.findall(r'(?m)^class_name (\w+)','\n'.join(open(p).read() for p in src)))
C='(?:'+'|'.join(sorted(classes))+')'
make=re.compile(rf'\b({C})\.(?:new|create|restore|from_\w+|copy)\(.*\bif\b.*\belse\b.*\b({C})\.(?:new|create|restore|from_\w+|copy)\(')
for p in src:
    for n,l in enumerate(open(p),1):
        m=make.search(l.split('#')[0])
        if m and m[1]!=m[2]: bad.append(f'{p}:{n}: ternary mixes {m[1]} and {m[2]}')
rows={}
for p in glob.glob('locale/*.csv'):
    for r in csv.DictReader(open(p)):
        if r['keys'] in rows: bad.append(f'duplicate key {r["keys"]}')
        rows[r['keys']]=r
        if not r['en'].strip() or not r['es'].strip(): bad.append(f'empty text {r["keys"]}')
        if sorted(re.findall(r'\{\w+\}',r['en']))!=sorted(re.findall(r'\{\w+\}',r['es'])): bad.append(f'placeholders differ {r["keys"]}')
for p in src:
    if p.startswith('scripts'):
        for k in re.findall(r'\btr\("([a-z_]+\.[a-z_0-9.]+)"\)',open(p).read()):
            if k not in rows and not k.endswith('.'): bad.append(f'{p}: unknown text {k}')
if os.path.exists('assets/manifest.csv'):
    listed={r['path'] for r in csv.DictReader(open('assets/manifest.csv'))}
    for p in glob.glob('assets/**/*',recursive=True)+['icon.svg']:
        if os.path.isfile(p) and not p.endswith(('.import','.csv','.txt','.gdshader','.uid')) and p not in listed: bad.append(f'no licence row: {p}')
print('\n'.join(bad[:60])); print('lint failures:',len(bad)); sys.exit(bool(bad))
