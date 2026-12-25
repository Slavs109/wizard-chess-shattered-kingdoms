"""Merges tools/manifest_*.csv into assets/manifest.csv, keeping only files that exist."""
import csv,glob,os
os.chdir(os.path.dirname(os.path.abspath(__file__))+'/..'); rows={}
for m in sorted(glob.glob('tools/manifest_*.csv')):
    for r in csv.reader(open(m)):
        if r and r[0]!='path' and os.path.exists(r[0]): rows[r[0]]=r
with open('assets/manifest.csv','w',newline='') as f:
    w=csv.writer(f); w.writerow('path,source,author,license,attribution,modifications,verification_status'.split(',')); w.writerows(rows[k] for k in sorted(rows))
print(len(rows),'assets')
