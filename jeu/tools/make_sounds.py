#!/usr/bin/env python3
"""Sons du jeu fabriqués à partir de vraies prises (tools/sons_src, voir CREDITS.md). Usage : python make_sounds.py [noms…]  (ex. : carre pole vent ; sans nom : tout ; numpy, scipy, ffmpeg)
Glisse : une vraie descente à skis, enregistrée sur le skieur, triée passage par passage (glisse calme, glisse vive, virage appuyé, dérapage) ; chaque boucle refond des
centaines de ces passages sur un anneau (pas de couture), gauche et droite différentes, chacune d'une autre longueur pour que rien ne revienne en même temps.
Chocs : vraies chutes, vrais paquets de neige et vrais impacts, plusieurs versions de chacun, en stéréo. Tout sort au même niveau (boucles : -20 dB en moyenne ; chocs : -15 dB sur
leur plus fort dixième de seconde) : le dosage se fait dans scripts/ski_audio.gd. Lieux (terrasse, forêt, remontée, tir lointain) : `make_sounds.py lieux`. Écran et fêtes : make_bravo.py.
Juger le résultat sans l'entendre : tools/ecoute.py."""
import numpy as np, wave, os, subprocess, sys
from scipy.signal import butter, sosfilt, resample_poly, fftconvolve, stft, istft
from scipy.ndimage import gaussian_filter1d, median_filter, uniform_filter1d
SR = 44100; R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); SRC = os.path.join(R, "tools", "sons_src"); OUT = os.path.join(R, "sounds"); rng = np.random.default_rng(3); C = {}
def src(n):
    if n not in C:
        a = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SRC, n + ".ogg"), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, "<f4").astype(float)
        a = a - a.mean(); C[n] = a / np.abs(a).max()
    return C[n]
def band(x, lo, hi, o=2):
    if lo: x = sosfilt(butter(o, lo, "high", fs=SR, output="sos"), x)
    if hi: x = sosfilt(butter(o, hi, "low", fs=SR, output="sos"), x)
    return x
def pitch(x, f): return np.interp(np.arange(0, len(x) - 1, f), np.arange(len(x)), x)
def shape(x, pts, amount=1.0):
    """ramène le spectre moyen de x vers la courbe pts [(Hz, dB)…], sans toucher à la texture dans le temps ; anneau = pas de couture"""
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); lf = np.log(np.maximum(f, 20)); g = np.linspace(np.log(20), np.log(20000), 160); e = np.array([np.sqrt((np.abs(X[(lf > a - .12) & (lf < a + .12)]) ** 2).mean() + 1e-12) for a in g])
    want = 10 ** (np.interp(g, np.log([p[0] for p in pts]), [p[1] for p in pts]) / 20); k = np.clip(want / e / np.median(want / e), 1e-3, 1e3) ** amount; return np.fft.irfft(X * np.interp(lf, g, gaussian_filter1d(k, 1.5)), len(x))
def crunch(names, thr=0.12):
    """instants où la neige craque vraiment dans la prise : les grains partent de là"""
    P = []
    for n in names:
        a = band(src(n), 250, 0); e = gaussian_filter1d(np.abs(a), 220); b = a / np.abs(a).max(); P += [(b, i) for i in np.nonzero(e > np.quantile(e, 1 - thr))[0][::40]]
    return P
def cloud(P, sec, dens, dur, pit, amp=1.2):
    """nuage de grains sur un anneau : dens par seconde, dur (min, max) en s, hauteur (min, max), amp = inégalité des grains"""
    n = int(sec * SR); o = np.zeros(n)
    for _ in range(int(dens * sec)):
        a, i = P[rng.integers(len(P))]; m = int(rng.uniform(*dur) * SR); f = rng.uniform(*pit); s = a[max(0, i - 200):max(0, i - 200) + int(m * f) + 2]
        if len(s) < 60: continue
        g = pitch(s, f)[:m]; k = np.minimum(np.linspace(0, 12, len(g)), 1) * np.linspace(1, 0, len(g)) ** 1.5; g = g * k / (np.sqrt((g ** 2).mean()) + 1e-4) * min(rng.lognormal(0, amp), 2.6) * .1
        t = rng.integers(n); j = (t + np.arange(len(g))) % n; o[j] += g
    return o
def bed(names, sec, dur=1.6, pit=(.94, 1.06), n_over=5):
    """fond continu : longs morceaux fondus les uns dans les autres, sur un anneau"""
    n = int(sec * SR); o = np.zeros(n); m = int(dur * SR); w = np.hanning(m); cnt = int(sec / dur * n_over)
    for c in range(cnt):
        a = src(names[rng.integers(len(names))]); a = a / (a.std() + 1e-9); f = rng.uniform(*pit); L = int(m * f) + 2; i = rng.integers(0, len(a) - L); g = pitch(a[i:i + L], f)[:m]; g = g * w[:len(g)]; o[(int((c + rng.uniform(-.4, .4)) * n / cnt) + np.arange(len(g))) % n] += g
    return o
def gust(n, k, lo, hi):
    """lentes vagues d'intensité, périodiques"""
    t = np.arange(n) / n * 2 * np.pi; g = sum(np.sin(t * q + rng.uniform(0, 6.28)) / np.sqrt(q) for q in range(1, k + 1)); g = (g - g.min()) / (g.max() - g.min()); return lo + (hi - lo) * g
def stereo(f, mix=.45):
    """gauche et droite tirées séparément + une part commune : large mais présent"""
    a, b, c = f(), f(), f(); return np.stack([a + mix * c, b + mix * c], 1)
def sans_chant(x, marge=1.25):
    """un vrai vent siffle et hurle sur quelques notes : chaque note qui dépasse ses voisines est ramenée à leur niveau, il ne reste que le souffle. Anneau gardé sans couture"""
    b = SR; y = np.concatenate([x[-b:], x, x[:b]]); _, _, Z = stft(y, SR, nperseg=4096, noverlap=3072); A = np.abs(Z)
    d = uniform_filter1d(median_filter(A, (81, 1)), 9, axis=1) + 1e-9; Z = Z * np.minimum(1, marge * d / (A + 1e-9)); _, o = istft(Z, SR, nperseg=4096, noverlap=3072); return o[b:b + len(x)]
def debruite(x, moins=10, k=1.6):
    """enlève le souffle de fond d'une prise, sans la vider : chaque fréquence restée à son niveau le plus bas perd `moins` dB, au plus"""
    _, _, Z = stft(x, SR, nperseg=2048, noverlap=1536); A = np.abs(Z); fond = gaussian_filter1d(np.quantile(A, .25, axis=1), 3)[:, None] * k
    g = np.clip((A - fond) / (fond + 1e-9), 0, 1); g = uniform_filter1d(uniform_filter1d(g, 7, axis=1), 5, axis=0); _, o = istft(Z * (10 ** (-moins / 20) + (1 - 10 ** (-moins / 20)) * g), SR, nperseg=2048, noverlap=1536); return np.pad(o, (0, max(0, len(x) - len(o))))[:len(x)]
def boucle(x, fondu=3.0):
    """la fin se fond dans le début : boucle sans couture"""
    m = int(fondu * SR); w = np.sqrt(np.linspace(0, 1, m)); o = x[:-m].copy(); o[:m] = o[:m] * w + x[-m:] * w[::-1]; return o
def sans_choc(x, court=.05, long=.7, force=.85):
    """un à-coup dans un roulement est rabattu sur le niveau qui l'entoure"""
    e = lambda s: np.sqrt(uniform_filter1d(uniform_filter1d(x ** 2, int(s * SR)), int(s * SR))) + 1e-9
    return x / np.maximum(1, e(court) / e(long)) ** force
def cloche(x, monte, descend):
    """entre et sort en douceur (s)"""
    n = len(x); t = np.arange(n) / SR; return x * np.sin(np.clip(t / monte, 0, 1) * np.pi / 2) ** 2 * np.sin(np.clip((t[-1] - t) / descend, 0, 1) * np.pi / 2) ** 2
def ogg(name, x, crete, hz=32000, q=2):
    """sons de lieux : une voie, en Ogg (dix fois plus légers) ; crete = niveau du passage le plus fort, sur 0,4 s, en dB"""
    if not voulu(name): return
    x = x - x.mean(); e = np.sqrt(uniform_filter1d(x ** 2, int(.4 * SR)).max()); x = x * 10 ** (crete / 20) / e; x = np.where(np.abs(x) > .7, np.sign(x) * (.7 + .27 * np.tanh((np.abs(x) - .7) / .27)), x); f = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-ar", str(hz), "-c:a", "libvorbis", "-q:a", str(q), "-fflags", "+bitexact", "-flags:a", "+bitexact", f], input=x.astype("<f4").tobytes(), check=True); print("%-14s %5.2f s %4d ko" % (name, len(x) / SR, os.path.getsize(f) / 1000))
SEUL = sys.argv[1:]
def voulu(name): return not SEUL or any(name == a or name.startswith(a + "_") and name[len(a) + 1:].isdigit() for a in SEUL)
def ecrit(name, x, q, hz=SR):
    x = np.where(np.abs(x) > .6, np.sign(x) * (.6 + .29 * np.tanh((np.abs(x) - .6) / .29)), x); f = os.path.join(OUT, name + ".ogg")      # crêtes arrondies, jamais coupées
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[1]), "-i", "-", "-ar", str(hz), "-c:a", "libvorbis", "-q:a", str(q), "-fflags", "+bitexact", "-flags:a", "+bitexact", f], input=x.astype("<f4").tobytes(), check=True); print("%-14s %5.2f s %d voie(s) %4d ko" % (name, len(x) / SR, x.shape[1], os.path.getsize(f) / 1000))
def tapis(name, f, q=2.2, mix=.35, hz=SR):
    """boucle : f() fabrique une voie ; gauche et droite tirées séparément + une part commune ; niveau moyen -20 dB"""
    if not voulu(name): return
    a, b, c = f(), f(), f(); x = np.stack([a + mix * c, b + mix * c], 1); x = x - x.mean(0); ecrit(name, x * .1 / np.sqrt((x ** 2).mean()), q, hz)
def choc(name, x, q=3, fort=-15.0):
    """bruit ponctuel : au même niveau que les autres sur son plus fort dixième de seconde, ni clic au début ni coupure à la fin"""
    x = np.atleast_2d(x.T).T; x = x - x.mean(0); n = len(x); x = x * (np.minimum(1, np.arange(n) / (.002 * SR)) * np.minimum(1, np.arange(n)[::-1] / (.12 * SR)) ** 1.5)[:, None]
    e = np.sqrt(uniform_filter1d((x ** 2).mean(1), int(.1 * SR)).max()); ecrit(name, x * 10 ** (fort / 20) / e, q)
NEIGE = crunch(["neige_pas", "neige_mouillee"] + ["footstep_snow_00%d" % i for i in range(5)]); GLACE = crunch(["neige_glace"] + ["footstep_snow_00%d" % i for i in range(5)])
def passages(noms, bas, haut, dur=.6, clair=None):
    """trie une prise de ski : les instants où, pendant `dur` secondes, le niveau (600 à 5000 Hz) reste entre ces deux rangs (0 le plus calme, 1 le plus fort) ; clair = (min, max), rang de la part d'aigus"""
    P = []
    for n in noms:
        a = src(n); m = int(dur * SR); e = np.sqrt(uniform_filter1d(band(a, 600, 5000) ** 2, m, origin=0)); h = np.sqrt(uniform_filter1d(band(a, 5000, 0) ** 2, m)) / (e + 1e-9); pas = range(m // 2 + 200, len(a) - m, SR // 20); r = lambda v: np.argsort(np.argsort(v[list(pas)])) / len(pas); R, H = r(e), r(h)
        P += [(a, i - m // 2) for k, i in enumerate(pas) if bas <= R[k] <= haut and (clair is None or clair[0] <= H[k] <= clair[1])]
    return P
def refonte(P, sec, dur=.6, dense=2.4, pit=(.95, 1.06), egal=.8):
    """les passages triés, refondus les uns dans les autres sur un anneau : la vraie texture reste, l'ordre jamais le même ; egal : à quel point ils sont ramenés au même niveau"""
    n = int(sec * SR); o = np.zeros(n); cnt = int(sec / dur * dense); ref = np.median([np.sqrt((a[i:i + int(dur * SR)] ** 2).mean()) for a, i in P[::max(1, len(P) // 200)]]) + 1e-9
    for c in range(cnt):
        a, i = P[rng.integers(len(P))]; m = int(dur * rng.uniform(.75, 1.25) * SR); f = rng.uniform(*pit); s = a[i:i + int(m * f) + 2]
        if len(s) < m * f: continue
        g = pitch(s, f)[:m]; g = g * np.hanning(len(g)) * (ref / (np.sqrt((g ** 2).mean()) + ref * .05)) ** egal; j = int((c + rng.uniform(-.25, .25)) * n / cnt); o[(j + np.arange(len(g))) % n] += g
    return o
def loops():
    P = ["ski_piste"]; lent = passages(P, .04, .30, .7); vif = passages(P, .38, .62, .7); plein = passages(P, .74, .97, .6, (0, .6)); rape = passages(P, .62, .99, .45, (.45, 1)); mou = passages(["ski_droit"], .1, .95, .7) + passages(["ski_molle2"], .3, .9, .6); vague = lambda s, k, a: gust(int(s * SR), k, a, 1.0)
    tapis("glisse", lambda: shape(refonte(lent, 29, .7), [(60, -34), (160, -14), (450, 0), (1600, -1), (3500, -7), (7000, -13), (13000, -25)], .7) * vague(29, 23, .72))      # semelles sur le velours, au calme : souffle fin et granuleux
    tapis("file", lambda: shape(refonte(vif, 37, .7), [(60, -30), (150, -10), (400, 0), (1500, -1), (3500, -6), (7000, -11), (13000, -22)], .7) * vague(37, 31, .72))      # la même neige à pleine vitesse
    tapis("molle", lambda: shape(refonte(mou, 27, .7), [(60, -28), (150, -8), (350, 0), (900, -2), (2200, -8), (5000, -17), (12000, -36)], .7) * vague(27, 19, .7), hz=32000)      # neige molle du bas : plus sourde, plus lourde
    tapis("carre", lambda: shape(refonte(plein, 31, .6), [(60, -22), (130, -6), (300, 0), (1200, 0), (3000, -6), (6500, -12), (13000, -25)], .7) * vague(31, 47, .68))      # virage appuyé : la carre taille, pleine et serrée
    tapis("derape", lambda: shape(refonte(rape, 23, .45, egal=.6), [(80, -26), (250, -7), (700, 0), (2500, -1), (5500, -7), (13000, -20)], .7) * vague(23, 60, .55))      # skis en travers : ça râpe et ça broute
    tapis("dure", lambda: shape(sans_fin(refonte(passages(["glace", "glace2"], .45, .97, .3), 19, .3, 2.6, (.7, 1.0), .7)) + .5 * refonte(rape, 19, .45), [(80, -30), (300, -8), (900, 0), (2600, -1), (5000, -8), (12000, -24)], .8) * vague(19, 60, .5), q=2)      # neige dure des hauts bien raides : plus sèche
    pas = crunch(["pas_poudre", "pas_profond", "neige_mouillee"], .2); lg = passages(["luge"], .15, .95, .8) + passages(["ski_molle"], .1, .8, .7, (0, .5))
    tapis("poudre", lambda: shape(refonte(lg, 31, .8) / .02 + .5 * cloud(pas, 31, 170, (.08, .30), (.45, .9), .6) / .02, [(45, -10), (110, 0), (300, -1), (900, -8), (2500, -17), (6000, -28), (12000, -46)], .8) * vague(31, 23, .66), q=2, hz=32000)      # poudreuse : large et feutrée
    tapis("corps", lambda: shape(cloud(crunch(["corps_neige", "pas_profond"], .25), 13, 230, (.05, .22), (.6, 1.1), .8), [(60, -8), (150, 0), (600, -2), (2000, -8), (5000, -17), (12000, -34)], .7) * vague(13, 26, .45), q=2, hz=32000)      # un corps qui glisse dans la neige
    tapis("pierre", lambda: shape(cloud(crunch(["impact_mining_00%d" % i for i in range(5)] + ["impact_plate_light_00%d" % i for i in range(5)] + ["neige_glace"]), 11, 150, (.02, .08), (.7, 1.5), .6), [(80, -10), (400, 0), (1800, -2), (5000, -10), (12000, -26)]), q=2, hz=32000)
    fer = [k for k in passages(["rail1"], .60, .93, .28) + passages(["rail2"], .2, .9, .4)]
    tapis("rail", lambda: shape(sans_fin(refonte(fer, 17, .28, 3, (.62, .9), .9)), [(70, -20), (200, -5), (450, 0), (1200, -4), (2600, -11), (5000, -20), (11000, -38)], .85) * vague(17, 34, .7), q=2, hz=32000)      # vrai métal sur un vrai rail, plus grave, ses notes rabattues
    tapis("vent", lambda: shape(sans_fin(bed(["vent_oreilles", "vent_oreilles", "vent_grave"], 41, 1.7, (1.1, 1.5))), [(35, -16), (80, -4), (180, 0), (450, -4), (1000, -11), (3000, -25), (9000, -46)], .8) * vague(41, 60, .6), q=1, hz=32000)      # l'air sur les oreilles, avec ses vrais remous
    tapis("souffle", lambda: shape(sans_fin(bed(["vent_pins", "vent_rafale"], 33, .9)), [(150, -30), (500, -8), (1300, 0), (3500, -6), (8000, -17), (15000, -32)], .8) * vague(33, 40, .6), q=1)      # l'air qui file, à grande vitesse et en l'air
    tapis("montagne", lambda: shape(sans_fin(bed(["vent_sommet", "vent_hiver1"], 43, 3.0)), [(50, -18), (140, -2), (350, 0), (900, -8), (2500, -20), (8000, -42)], .7) * vague(43, 9, .35), q=1, mix=.25, hz=32000)
    tapis("arbres", lambda: shape(sans_fin(bed(["vent_pins"], 37, 2.4)), [(80, -20), (250, -6), (800, 0), (2200, -4), (6000, -15), (12000, -32)], .6) * vague(37, 9, .3), q=1, mix=.2, hz=32000)      # vrai vent dans de grands pins
    tapis("cable", lambda: shape(sans_fin(refonte(passages(["siege"], .03, .75, 1.5), 19, 1.5, 3)), [(60, -14), (140, -2), (400, 0), (1200, -7), (3500, -16), (9000, -36)], .7) * vague(19, 7, .6), q=1, hz=32000)      # assis sur le siège : le câble, l'air
    if voulu("passe"): x = shape(refonte(passages(["passage1", "passage2", "passage3"], .55, .97, .6), 21, .6), [(100, -26), (300, -6), (900, 0), (2500, -2), (6000, -9), (12000, -22)], .7) * vague(21, 26, .45); x = x - x.mean(); ecrit("passe", x[:, None] * .1 / x.std(), 2, 32000)      # un autre skieur, entendu du bord de la piste
def sans_fin(x): return sans_chant(sans_choc(x, .05, .9, .6), 1.15)
def dull(n, t): a = src(n); return a * np.exp(-np.arange(len(a)) / SR / t)      # choc raccourci : pas de grave qui traîne
def lay(sec, *L):
    """couches (son, instant, volume, hauteur, grave, aigu)"""
    o = np.zeros(int(sec * SR))
    for n, t, v, f, lo, hi in L:
        a = n if isinstance(n, np.ndarray) else src(n); a = band(pitch(a, f), lo, hi); a = a / (np.abs(a).max() + 1e-9) * v; i = int(t * SR); a = a[:len(o) - i]; o[i:i + len(a)] += a
    return o * np.minimum(1, np.linspace(sec * 12, 0, len(o)))
def sans_note(a, marge=1.5):
    """un choc qui tinte : ses notes tenues sont rabattues sur leurs voisines, le coup reste"""
    b = 4096; y = np.concatenate([np.zeros(b), a, np.zeros(b)]); _, _, Z = stft(y, SR, nperseg=2048, noverlap=1536); A = np.abs(Z); d = median_filter(A, (31, 1)) + 1e-9; _, o = istft(Z * np.minimum(1, marge * d / (A + 1e-9)), SR, nperseg=2048, noverlap=1536); return o[b:b + len(a)]
def large(f, mix=.8):
    """un choc en stéréo : le coup au milieu, la neige qui retombe autour. f(cote) rend (coup, neige) ; seul le second change d'un côté à l'autre"""
    c, g = f(0); _, d = f(1); return np.stack([c + g, c + d], 1)
def cale(n, t0, dur, traine):
    """le même, calé sur le plus fort de son attaque : le bruit part quand les skis touchent, jamais un quart de seconde après"""
    e = np.sqrt(uniform_filter1d(src(n)[int(t0 * SR):int((t0 + .45) * SR)] ** 2, int(.02 * SR))); i = int(e.argmax()); return coupe(n, t0 + max(0, i - .035 * SR) / SR, dur, .012, traine)
def coupe(n, t0, dur, attaque=.004, traine=None):
    """un morceau de prise, entré net et sorti en douceur"""
    a = src(n)[int(t0 * SR):int((t0 + dur) * SR)].copy(); q = np.arange(len(a)) / SR; a *= np.minimum(1, q / attaque) * np.clip((q[-1] - q) / (dur * .5), 0, 1) ** 1.3; return a * np.exp(-q / traine) if traine else a
def spray(sec, dens, dur=(.02, .09), pit=(.6, 1.3), fall=2.0, lo=200, hi=7000, P=None):
    """gerbe de neige qui retombe"""
    n = int(sec * SR); o = cloud(P or PLUIE, sec, dens, dur, pit, .8); return band(o, lo, hi) * np.linspace(1, 0, n) ** fall * np.minimum(1, np.linspace(0, sec * 90, n))
r5 = lambda n: "%s_00%d" % (n, rng.integers(5)); u = lambda a, b: rng.uniform(a, b)
PLUIE = crunch(["neige_tombe", "corps_neige", "neige_pas"], .3)                                  # vraie neige qui retombe
CHUTES = [5.0, 10.64, 16.54, 22.38]                                                                 # corps_neige : quatre vraies chutes d'un corps sur la neige dure
BLOCS = [1.21, 7.18, 13.47, 17.44, 19.58, 27.53, 31.19, 35.02, 37.57, 41.09, 44.26, 45.97, 47.76, 50.29]      # neige_tombe : paquets de neige qui s'effondrent
BOULES = ["boule%d" % i for i in range(1, 8)]
def shots():
    pose = lambda k: coupe("pas_poudre", .1 + .62 * k, .5); L = lambda s, *l: lay(s, *l)
    bloc = lambda k, q=.35: cale("neige_tombe", BLOCS[k % 14], 1.3, q); corps = lambda k, q=.25: cale("corps_neige", CHUTES[k % 4], 1.0, q); boule = lambda: src(BOULES[rng.integers(7)])
    # réceptions : effleurée, franche, lourde ; et le « flouf » de la poudreuse
    for i in range(5):
        c = L(.7, (dull(r5("footstep_snow"), .09), 0, .7, u(.7, .9), 90, 6000), (boule(), 0, .35, u(.6, .8), 120, 5000)); choc("pose_%d" % i, large(lambda k: (c, .30 * spray(.7, 420, (.015, .06), (.7, 1.3), 2.4, 300, 8000))))
    for i in range(6):
        c = L(1.0, (dull(r5("impact_soft_heavy"), .08), 0, .55, u(.8, 1), 45, 700), (corps(i), 0, .75, u(.9, 1.1), 70, 7000), (dull(r5("footstep_snow"), .12), .01, .5, u(.6, .8), 90, 6000)); choc("land_%d" % i, large(lambda k: (c, .36 * spray(1.0, 520, (.02, .08), (.6, 1.2), 1.9, 220, 8000))))
    for i in range(5):
        c = L(1.7, (dull(r5("impact_punch_heavy"), .14), 0, .6, u(.6, .75), 38, 500), (bloc(i * 3 + 9), 0, .8, u(.8, .95), 55, 7000), (corps(i + 1), .005, .6, u(.75, .9), 60, 6000), (bloc(i), .10, .30, u(.8, 1), 150, 6000)); choc("lourd_%d" % i, large(lambda k: (c, .34 * spray(1.7, 420, (.03, .12), (.5, 1.1), 1.7, 180, 7000))))
    for i in range(6):
        c = L(1.5, (dull(r5("impact_soft_heavy"), .13), 0, .5, u(.55, .7), 38, 380), (bloc((5, 6, 8, 2, 12, 3)[i], .30), .0, .8, u(.6, .75), 45, 1500)); e = np.sin(np.clip(np.arange(len(c)) / (.03 * SR), 0, 1) * np.pi / 2) ** 2; choc("flouf_%d" % i, large(lambda k: (c * e, .34 * spray(1.5, 260, (.06, .22), (.35, .8), 1.5, 110, 3000))))      # sourd, sans attaque : la neige avale le choc
    for i in range(6):
        c = L(.9, (corps(i), 0, .8, u(.7, .95), 60, 5000), (dull(r5("impact_soft_medium"), .08), 0, .4, u(.7, .9), 45, 600), (bloc(i + 4, .2), .03, .4, u(.7, 1), 90, 5000)); choc("roule_%d" % i, large(lambda k: (c, .3 * spray(.9, 380, (.03, .1), (.5, 1.1), 1.8, 180, 6000))))      # le corps roule
    for i in range(5):      # chute : le choc, le corps qui roule, et tout au plus un ski qui cogne
        l = [(dull(r5("impact_punch_heavy"), .12), 0, .55, u(.7, .9), 40, 900), (corps(i), 0, .9, u(.8, .95), 55, 7000), (bloc(i * 2 + 1), .05, .5, u(.75, .95), 80, 6000)]; t = u(.30, .42)
        while t < 1.45: l += [(corps(int(rng.integers(4))) if rng.random() < .5 else bloc(int(rng.integers(14)), .2), t, .55 * (1 - t / 2.1), u(.75, 1.15), 80, 6000)]; t += u(.24, .42)
        l += [(dull(r5("impact_wood_light"), .05), u(.12, .5), .14, u(.7, .9), 200, 3500)]; c = L(2.3, *l); choc("crash_%d" % i, large(lambda k: (c, .36 * spray(2.3, 420, (.02, .1), (.5, 1.2), 1.4, 160, 7000))))
    aig = crunch(["aiguilles", "feuillage"], .35)
    for i in range(4):      # tronc : bois sourd, puis la neige des branches qui tombe
        c = L(2.3, (sans_note(src(r5("impact_wood_heavy"))), 0, .8, u(.6, .8), 45, 2200), (dull(r5("impact_punch_medium"), .1), .004, .5, u(.7, .9), 45, 1500), (corps(i), .01, .45, u(.8, 1), 80, 5000), (bloc(i * 3), .38, .40, u(.8, 1), 90, 5000)); choc("tree_%d" % i, large(lambda k: (c, .30 * spray(2.3, 260, (.03, .12), (.4, 1.0), 1.1, 120, 6000) + .20 * band(cloud(aig, 2.3, 170, (.02, .08), (.6, 1.0), .7), 700, 7000) * np.exp(-np.linspace(0, 6, int(2.3 * SR))))))
    for i in range(5):      # feuillage traversé : vraies aiguilles, et leur neige
        e = cloche(np.ones(int(.85 * SR)), .06, .6); choc("branch_%d" % i, large(lambda k: (L(.85, (dull(r5("impact_wood_light"), .03), .02, .10, u(.8, 1.1), 250, 3500)), e * (.8 * band(cloud(aig, .85, 520, (.02, .09), (.45, .9), .8), 350, 7000) + .5 * spray(.85, 300, (.03, .1), (.5, 1.0), 1.4, 150, 5000)))))
    for i in range(4): c = L(1.2, (sans_note(dull(r5("impact_mining"), .10)), 0, .8, u(.7, .95), 50, 4500), (sans_note(src(r5("impact_plate_medium"))), .004, .3, u(.6, .85), 200, 4500), (corps(i), .01, .45, u(.9, 1.1), 90, 6000)); choc("rock_%d" % i, large(lambda k: (c, .28 * spray(1.2, 420, (.015, .07), (.7, 1.3), 1.8, 250, 7000))))
    for i in range(4): c = L(1.2, (sans_note(src(r5("impact_plank_medium"))), 0, .8, u(.75, .95), 50, 4000), (sans_note(src(r5("impact_wood_medium"))), .003, .6, u(.65, .85), 50, 2800), (boule(), .015, .4, u(.6, .8), 100, 5000)); choc("wood_%d" % i, large(lambda k: (c, .22 * spray(1.2, 300, (.02, .09), (.6, 1.2), 1.7, 200, 6000))))
    for i in range(4): c = L(1.3, (sans_note(dull(r5("impact_metal_medium"), .16), 2.2), 0, .7, u(.5, .68), 90, 3800), (sans_note(dull(r5("impact_plate_medium"), .14)), .003, .6, u(.55, .75), 60, 3200), (dull(r5("impact_punch_medium"), .1), 0, .5, u(.7, .9), 45, 1200)); choc("metal_%d" % i, large(lambda k: (c, .10 * spray(1.3, 300, (.02, .06), (.7, 1.2), 2.2, 300, 6000))))      # mât, rail : un coup sourd, qui ne tinte pas
    for i in range(4): choc("flex_%d" % i, lay(.6, (sans_note(src(r5("impact_tin_medium"))), 0, .3, u(1.0, 1.3), 300, 4500), (r5("impact_wood_light"), 0, .8, u(.95, 1.3), 180, 4500), (r5("impact_wood_light"), .055, .3, u(1.1, 1.5), 250, 4500), (r5("impact_wood_light"), .11, .14, u(1.2, 1.6), 250, 4500), (boule(), .0, .4, .8, 200, 6000)), fort=-17)      # piquet souple : claque et vibre
    for i in range(3): c = L(1.4, (dull(r5("impact_soft_medium"), .12), 0, .6, u(.6, .8), 50, 1200), (corps(i), .0, .5, u(.8, 1), 90, 5000), *[(sans_note(src(r5("impact_metal_light"))), u(.03, .5), u(.02, .05), u(.45, .7), 500, 4000) for k in range(5)], (r5("footstep_grass"), .02, .5, u(.6, .8), 200, 5000)); choc("net_%d" % i, large(lambda k: (c, .30 * spray(1.4, 320, (.02, .09), (.6, 1.2), 1.7, 200, 6000))))
    for i in range(8): choc("pole_%d" % i, lay(.36, (dull(r5("footstep_snow"), .05), 0, .7, u(1.0, 1.35), 180, 6000), (coupe("pas_poudre", u(.2, 17), .16, .004, .05), .004, .6, u(1.2, 1.6), 250, 6500), (.4 * spray(.24, 420, (.01, .035), (.8, 1.4), 2.2, 500, 7500), .015, .35, 1, 0, 0)), fort=-19)      # bâton : une pointe qui s'enfonce dans la neige, aucun métal
    rape = passages(["ski_piste"], .7, .98, .3)
    for i in range(4):      # impulsion : les carres raclent, puis plus rien
        def g(k): a, j = rape[rng.integers(len(rape))]; m = int(.42 * SR); q = np.arange(m) / SR; s = band(a[j:j + m], 220, 8000); s = s / (s.std() + 1e-9) * .1 * np.minimum(1, q / .035) * np.exp(-np.maximum(0, q - .05) / .075); return np.concatenate([s, np.zeros(int(.25 * SR))])
        c = lay(.67, (dull(r5("footstep_snow"), .08), 0, .28, u(.7, .9), 90, 4000)); choc("jump_%d" % i, large(lambda k: (c[:int(.67 * SR)], np.pad(g(k), (0, 99))[:len(c)] + .12 * spray(.67, 380, (.015, .05), (.8, 1.4), 1.8, 400, 8000)[:len(c)])))
    for i in range(4):      # sapin, piquet ou skieur frôlé : aiguilles et poudre qui glissent, sans rafale de vent (elle hurlait)
        n = int(.6 * SR); e = np.hanning(n) ** 1.6; choc("whoosh_%d" % i, large(lambda k: (0 * e, e * (.8 * band(cloud(aig, .6, 900, (.012, .05), (.5, .9), .5), 350, 6500) + .6 * band(cloud(PLUIE, .6, 900, (.01, .035), (.7, 1.3), .4), 350, 5200)))), fort=-17)
    for i in range(4):      # figure lancée : de l'air et du tissu, large et sourd, aucune note
        n = int(.75 * SR); e = np.hanning(n) ** 1.4 * (1 + .35 * gust(n, 30, 0, 1)); f = u(.85, 1.2); choc("air_%d" % i, large(lambda k: (0 * e, e * shape(band(rng.standard_normal(n), 90, 0), [(60, -26), (180, -4), (420 * f, 0), (900 * f, -5), (2200, -15), (6000, -30), (14000, -50)]))), q=2, fort=-19)
    hall = rng.standard_normal(int(2.6 * SR)) * np.exp(-np.linspace(0, 6.5, int(2.6 * SR))); hall = band(hall, 200, 2600); hall /= np.sqrt((hall ** 2).sum())
    def far(a, lo, hi, wet): a = np.concatenate([band(a, lo, hi), np.zeros(int(2.0 * SR))]); v = a + wet * fftconvolve(a, hall)[:len(a)]; e = np.arange(len(v)) / SR; return v * np.clip((e[-1] - e) / .8, 0, 1) * np.clip(e / .03, 0, 1)
    for i, (n, f) in enumerate((("corneille1", 1.22), ("corneille2", 1.12), ("corneille3", 1.3), ("corneille4", 1.18))):
        a = pitch(src(n), f); a = np.where(gaussian_filter1d(np.abs(a), 900) > .02, a, a * .3); ogg("bird_%d" % i, far(a, 500, 4200, .7), -18)
    ogg("bells_0", far(src("cloches") * np.clip(np.linspace(0, 6, len(src("cloches"))), 0, 1), 150, 1600, 1.0), -18, 24000)
def lieux():
    """la montagne selon l'endroit (scripts/ambiances.gd) : tout est lointain, sourd, sans attaque nette"""
    a, b = src("terrasse_1"), src("terrasse_2")                        # deux vraies terrasses : la première porte les couverts, la seconde épaissit le murmure ; trop sourd pour qu'on y suive une phrase
    n = min(len(a), len(b)); a = debruite(band(a[:n], 240, 0), 9); b = debruite(band(b[:n], 260, 2600), 12); m = a / a.std() + .75 * b / b.std()
    m = m / (np.sqrt(uniform_filter1d(uniform_filter1d(m ** 2, 2 * SR), 2 * SR)) + 1e-9) ** .6; m = np.clip(m, -5 * m.std(), 5 * m.std()); ogg("terrasse", boucle(band(band(m, 250, 3200, 1), 0, 6500)), -18)      # aucun éclat de voix ne sort du lot
    g = src("galets"); d = 10 * SR
    for i in range(6): ogg("galets_%d" % i, cloche(sans_choc(band(debruite(g[i * d:(i + 1) * d], 14), 130, 1000))[int(2.2 * SR):int(8.4 * SR)], 2.6, 3.4), -18, 24000, 1)      # un siège passe le pylône : le roulement gonfle et s'en va
    r = band(g[6 * d + 2000:], 90, 700); ogg("remontee", boucle(np.tile(band(sans_chant(r[:9 * SR]), 90, 0), 1), 2.0), -24, 24000, 1)      # le câble qui court, entre deux sièges
    h = src("neige_branche"); poudre = [debruite(band(h[int(q * SR):int((q + l) * SR)], 900, 7000), 14, 2.0) for q, l in ((3.9, 1.9), (6.7, 2.3), (6.9, 2.0))]; sourd = [band(h[int(q * SR):int((q + .9) * SR)], 70, 420) for q in (1.4, 8.05, 9.2)]
    for i in range(5):      # la neige glisse des aiguilles, coule, puis tombe : pof
        k = i % 3; v = pitch(poudre[k], u(.82, 1.1)); v = v / np.sqrt((v ** 2).mean()) * .1; N = int(3.4 * SR); o = np.zeros(N); T = int(u(.8, 1.0) * len(v)); e = np.arange(len(v)) / T; v = v * np.where(e < 1, np.clip(e, 0, 1) ** 1.6, np.exp(-(e - 1) * 9)); o[:len(v)] += v      # le chuchotement grandit jusqu'au pof
        def tombe(s, attaque, traine, fort): s = s / np.sqrt((s ** 2).mean()) * fort; q = np.arange(len(s)) / SR; s = s * np.sin(np.clip(q / attaque, 0, 1) * np.pi / 2) ** 2 * np.exp(-q / traine); j = T - int(attaque * SR * .7); s = s[:N - j]; o[j:j + len(s)] += s
        tombe(pitch(sourd[(i + 1) % 3], u(.9, 1.2)), .045, .16, .11); tombe(band(cloud(NEIGE, 1.5, 300, (.03, .12), (.45, .95), .8), 220, 3600), .05, .34, .17)
        ogg("paquet_%d" % i, cloche(band(o, 70, 5200), .05, 1.0), -18)
    z = src("mesange"); hall = rng.standard_normal(int(1.6 * SR)) * np.exp(-np.linspace(0, 7, int(1.6 * SR))); hall = band(hall, 1500, 6000); hall /= np.sqrt((hall ** 2).sum()); q = 0.0
    for i, l in enumerate((2.7, 1.7, 2.5, 3.0)):      # mésange noire dans une forêt suisse, l'hiver : reculée entre les troncs
        v = debruite(band(z[int(q * SR):int((q + l) * SR)], 3200, 8200, 4), 20, 2.2); q += l; v = np.concatenate([cloche(v, .12, .15), np.zeros(int(1.2 * SR))]); v = band(v + .16 * fftconvolve(v, hall)[:len(v)], 2500, 6200); ogg("mesange_%d" % i, cloche(v, .1, .5), -18)
    c = src("tir_lointain"); A, B = band(c[int(.17 * SR):int(1.8 * SR)], 55, 450), band(c[int(1.8 * SR):], 55, 320)
    for i in range(2):      # tir préventif, à des kilomètres : un coup sourd, l'écho des versants, puis la neige qui part
        o = np.zeros(int(9 * SR)); L = [(A, .15, 1.0, .85 - .1 * i, 380), (A, 1.1 + .3 * i, .30, .76, 260), (A, 2.3 + .5 * i, .15, .72, 200), (B, .9 + .3 * i, .30, .66, 240), (B, 3.0 + .4 * i, .10, .6, 180)]
        for s, t0, v, f, hi in L: s = band(pitch(s, f), 0, hi); s = cloche(s / np.abs(s).max(), .06, len(s) / SR * .6) * v; j = int(t0 * SR); s = s[:len(o) - j]; o[j:j + len(s)] += s
        ogg("tir_%d" % i, cloche(o, .1, 4.0), -18, 16000, 1)
if __name__ == "__main__":
    if SEUL == ["lieux"]: SEUL = []; lieux()
    else: loops(); shots(); lieux() if not SEUL else None
