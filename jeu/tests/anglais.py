#!/usr/bin/env python3
# anglais.py : cherche dans scripts/ les textes français qui ne sont pas dans la table (scripts/anglais.gd). Donne aussi des morceaux jamais affichés : à lire à l'œil.
import re, glob, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
norm = lambda s: re.sub(r'%[+.\d]*[sdf]', '7', s).replace('%%', '%').strip().lower()
keys = [k for k in re.findall(r'^\t\t"((?:[^"\\]|\\.)*)": ', open('scripts/anglais.gd').read(), flags=re.M)]
R = re.compile('|'.join('^' + '.+'.join(re.escape(x) for x in re.split(r'\{n?\}', k)).lower() + '$' for k in keys if not k.startswith('{n} :')), re.I)
fr = re.compile(r"[éèêàçùôîœ«»]|\b(le|la|les|des|du|de|un|une|et|sur|dans|avec|pour|tu|est|en|au|plus|sans|pas)\b", re.I)
for f in sorted(glob.glob('scripts/*.gd')):
    b = os.path.basename(f)[:-3]
    if b in ('anglais', 'langue'): continue
    for n, l in enumerate(open(f), 1):
        l = re.sub(r'(^|\t| {4,})#.*', '', l)
        if 'print(' in l and b == 'main' or 'push_warning' in l: continue
        for s in re.findall(r'"((?:[^"\\]|\\.)*)"', l):
            for p in re.split(r'\\n|\s+·\s+|\s{3,}', s):
                q = norm(p)
                if re.search('[a-zé]', q) and fr.search(p) and 'res://' not in p and not R.match(q): print(b, n, repr(p))
