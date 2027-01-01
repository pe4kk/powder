#!/usr/bin/env python3
"""Temps d'or, d'argent et de bronze et course d'exemple -> data/chronos.json

À refaire dès que la glisse, les bosses, le relief ou les tracés changent, depuis jeu/ (X = un dossier vide) :
  for i in 0 1 2 3; do DUREE=2400 tests/banc.sh humain $i/4 tenu,souple,bon 2 --ecrire=X/hum_$i.json; done
  for i in 0 1 2 3; do DUREE=2400 tests/banc.sh chrono $i/4 --schuss --ecrire=X/schuss; done
  python3 tools/make_medals.py X            # --essai : montre sans rien écrire
Les huit parts sont indépendantes : on peut en lancer plusieurs à la fois (environ 1,5 Go chacune ; durées dans jeu/README.md).

Deux robots donnent la référence de chaque parcours :
- « humain » (tests/humain.gd) joue au clavier, avec 0,2 s de réaction et une visée imparfaite ; meilleure de ses 4 descentes ;
- « rapide » (tests/chrono.gd --schuss) corrige 60 fois par seconde et freine juste avant les courbes : aucun humain n'est aussi régulier, d'où ses + 4 %.
Sur les pistes, la référence est le meilleur des deux ; en forêt et sur les itinéraires, « humain » seul (« rapide » y fonce dans les sapins).
  or     = référence - 5 % : plus vite que les robots, qui ne font pas de figures ; une figure posée donne de la vitesse pendant 15 s (Skier.part), et le bon robot avec 2 % de bonus en moyenne y est
           - 3 % seulement là où « humain » a battu « rapide » : ce sont les pistes à bosses, presque sans saut possible
  argent = or + 8 %, bronze = or + 18 % ; pistes à bosses : + 12 % et + 32 %                       (avant le 2026-12-24 : or = référence, puis + 10 % et + 25 %)
  forêt et itinéraires : or = référence - 8 %, argent + 15 %, bronze + 40 %       (avant le 2026-12-31 : - 2 %, + 12 %, + 32 % ; le bronze est resté le même)

Quelques pistes seulement (les bosses ont changé) : humain … --piste=Rouelles,Clair_Blanc, chrono i/4 Rouelles,Clair_Blanc --schuss …, puis make_medals.py X --garde : les autres gardent leurs temps."""
import json, sys, os, glob, re
FAST = 1.04
PISTE = (0.95, 1.08, 1.18)              # or (× référence), argent et bronze (× or)
BOSSES = (0.97, 1.12, 1.32)            # une bonne descente dans les bosses, sans rien de parfait, doit rapporter le bronze (Rouelles, 2026-12-28)
CHAMPS = {n for n in re.findall(r'"([^"]+)": \[', re.search(r'^BOSSES = \{(.*?)^NEUVES', open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'make_asperites.py')).read(), re.S | re.M)[1])}      # pistes à bosses
LIBRE = (0.92, 1.15, 1.40)            # or plus dur (sa demande du 2026-12-29 : trop facile en hors-piste, et l'élan des figures compte plus depuis la 0.2.11) ; le bronze ne bouge pas
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WILD = {g['nom'] for g in json.load(open(f'{R}/data/itineraires.json'))}

def juste(m, human):
    """Piste : « rapide » vise 60 fois par seconde, et sur les pistes qui tournent aucun clavier ne le suit : le 2026-12-31, sur 47 pistes sur 107, la meilleure de six descentes « humain » n'avait même pas le bronze.
    L'or reste dur (jusqu'à 18 % plus vite qu'« humain »), mais une bonne descente donne toujours le bronze, et l'argent est entre les deux."""
    o = max(m['or'], round(human * 0.82, 1)); b = max(round(o * m['bronze'] / m['or'], 1), round(human * 1.08, 1))
    return {**m, 'or': o, 'argent': max(round(o * m['argent'] / m['or'], 1), round((o * b) ** 0.5 * 0.985, 1)), 'bronze': b}

def medals(name, human, fast=None):
    """human, fast : meilleurs temps des robots (None si aucun n'est arrivé en bas)"""
    libre = name.startswith('Forêt ') or name in WILD
    ref = min([t for t in (human, None if libre and human else fast and fast * FAST) if t])
    k = LIBRE if libre else BOSSES if human and fast and human < fast * FAST else PISTE; g = round(ref * k[0], 1)
    if name in CHAMPS: k = (k[0], *BOSSES[1:])
    m = {'or': g, 'argent': round(g * k[1], 1), 'bronze': round(g * k[2], 1)}
    return m if libre or not human else juste(m, human)

if __name__ == '__main__':
    X = sys.argv[1]; D = {}; F = {}; out = {}; old = json.load(open(f'{R}/data/chronos.json'))
    for f in sorted(glob.glob(X + '/hum_[0-9].json')): D.update(json.load(open(f)))
    for f in sorted(glob.glob(X + '/schuss_[0-9].json')): F.update(json.load(open(f)))
    if '--juste' in sys.argv:                                                               # seulement rendre justes les médailles en place, sans refaire « rapide »
        F = {}; n = 0
        for k, r in D.items():
            h = [x['t'] for v in r.values() for x in v if x['ok']]
            if k not in old or k in WILD or k.startswith('Forêt ') or not h: continue
            m = juste(old[k], min(h)); n += m != old[k]
            if m != old[k]: print(f"{k:28s} humain {min(h):6.1f}   or {old[k]['or']:6.1f} -> {m['or']:6.1f}   argent {old[k]['argent']:6.1f} -> {m['argent']:6.1f}   bronze {old[k]['bronze']:6.1f} -> {m['bronze']:6.1f}")
            old[k] = m
        json.dump(old, open(f'{R}/data/chronos.json', 'w'), separators=(',', ':'), ensure_ascii=False); sys.exit(print(n, 'pistes changées'))
    for k, r in D.items():
        ok = [x for m in r.values() for x in m if x['ok']]; fast = F.get(k, {}).get('t')
        if not ok and not fast: print('??', k, ': aucun robot en bas, ancienne valeur gardée'); out[k] = old.get(k); continue
        g = min(ok, key=lambda x: (x['falls'], x['t'])) if ok else F[k]                                        # exemple : la plus propre
        out[k] = {**medals(k, min(x['t'] for x in ok) if ok else None, fast), 'ghost': g['ghost']}
        print(f"{k:30s} humain {min([x['t'] for x in ok], default=0):6.1f}  rapide {fast or 0:6.1f}  or {out[k]['or']:6.1f} (avant {old.get(k, {}).get('or', 0):6.1f})  argent {out[k]['argent']:6.1f}  bronze {out[k]['bronze']:6.1f}")
    out = {k: v for k, v in out.items() if v}
    for k, v in out.items():
        if 'lance' in old.get(k, {}): v.setdefault('lance', old[k]['lance'])                 # départ lancé : tests/lance.gd
    if '--garde' in sys.argv: out = {**old, **out}
    miss = set(old) - set(out)
    if miss: print('manquent :', sorted(miss))
    if '--essai' not in sys.argv: json.dump(out, open(f'{R}/data/chronos.json', 'w'), separators=(',', ':'), ensure_ascii=False)
    print(len(out), 'parcours')
