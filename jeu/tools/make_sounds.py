#!/usr/bin/env python3
"""Sons du jeu fabriqués à partir de vraies prises (tools/sons_src, voir CREDITS.md). Usage : python make_sounds.py [noms…]  (ex. : pole whoosh wind ; sans nom : tout ; numpy, scipy, ffmpeg)
Glisse : nuages de milliers de grains de vraie neige, posés sur un anneau (boucles sans couture), gauche et droite différentes.
Chocs : couches de vrais impacts, 4 à 6 versions de chacun. Lieux (terrasse, forêt, remontée, tir lointain) : `make_sounds.py lieux`. Les bips du chronomètre viennent de make_sounds_synth.py."""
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
        a = band(src(n), 250, 0); e = gaussian_filter1d(np.abs(a), 220); P += [(a / np.abs(a).max(), i) for i in np.nonzero(e > np.quantile(e, 1 - thr))[0][::40]]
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
        a = src(names[c % len(names)]); a = a / (a.std() + 1e-9); f = rng.uniform(*pit); L = int(m * f) + 2; i = rng.integers(0, len(a) - L); g = pitch(a[i:i + L], f)[:m]; g = g * w[:len(g)]; o[(int(c * n / cnt) + np.arange(len(g))) % n] += g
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
    x = x - x.mean(); e = np.sqrt(uniform_filter1d(x ** 2, int(.4 * SR)).max()); x = x * 10 ** (crete / 20) / e; x = np.where(np.abs(x) > .7, np.sign(x) * (.7 + .27 * np.tanh((np.abs(x) - .7) / .27)), x); f = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-ar", str(hz), "-c:a", "libvorbis", "-q:a", str(q), "-fflags", "+bitexact", "-flags:a", "+bitexact", f], input=x.astype("<f4").tobytes(), check=True); print("%-14s %5.2f s %4d ko" % (name, len(x) / SR, os.path.getsize(f) / 1000))
SEUL = [a for a in sys.argv[1:] if a != "rail"]
def save(name, x, rms=None, peak=.89):
    if SEUL and not any(name == a or name.startswith(a + "_") and name[len(a) + 1:].isdigit() for a in SEUL): return
    x = np.atleast_2d(x.T).T; x = x - x.mean(0)
    x = x * (10 ** (rms / 20) / np.sqrt((x ** 2).mean()) if rms else peak / np.abs(x).max())
    p = np.abs(x).max()
    if p > .97: x = np.where(np.abs(x) > .7, np.sign(x) * (.7 + .27 * np.tanh((np.abs(x) - .7) / .27)), x)      # crêtes arrondies, jamais coupées
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f: f.setnchannels(x.shape[1]); f.setsampwidth(2); f.setframerate(SR); f.writeframes((x * 32767).astype("<i2").tobytes())
    print("%-14s %5.2f s %d voie(s)" % (name, len(x) / SR, x.shape[1]))
NEIGE = crunch(["neige_pas", "neige_mouillee"] + ["footstep_snow_00%d" % i for i in range(5)]); GLACE = crunch(["neige_glace"] + ["footstep_snow_00%d" % i for i in range(5)])
def loops():
    s = 11.0; N = int(s * SR)
    save("glide", stereo(lambda: shape(cloud(NEIGE, s, 900, (.012, .05), (.8, 1.5), .5), [(60, -26), (200, -8), (600, 0), (2500, -3), (6000, -10), (12000, -24)]) * gust(N, 9, .75, 1.0)), rms=-21)      # semelles sur le velours : souffle granuleux
    save("carve", stereo(lambda: shape(cloud(NEIGE, s, 520, (.03, .12), (.55, 1.05), .6), [(50, -10), (130, 0), (500, 0), (1800, -4), (5000, -12), (11000, -28)]) * gust(N, 14, .6, 1.0)), rms=-18)      # la carre taille : grave et serré
    save("scrape", stereo(lambda: shape(cloud(GLACE, s, 420, (.02, .09), (.8, 1.7), .8), [(80, -18), (300, -5), (1200, 0), (3500, 0), (7500, -7), (14000, -20)]) * gust(N, 40, .45, 1.0)), rms=-17)      # dérapage : râpe et broute
    save("powder", stereo(lambda: shape(cloud(NEIGE, s, 260, (.08, .28), (.35, .8), .7), [(40, -6), (110, 0), (350, -4), (1200, -14), (4000, -28), (9000, -44)]) * gust(N, 10, .7, 1.0)), rms=-19)      # poudreuse : feutré
    save("rockslide", stereo(lambda: shape(cloud(crunch(["impact_mining_00%d" % i for i in range(5)] + ["impact_plate_light_00%d" % i for i in range(5)] + ["neige_glace"]), s / 2, 160, (.02, .08), (.8, 1.8), .6), [(80, -10), (400, 0), (2000, 0), (6000, -6), (12000, -20)])), rms=-18)
    w = 24.0; W = int(w * SR)
    save("wind", stereo(lambda: shape(sans_chant(bed(["vent_grave", "vent_rafale"], w, 1.2)), [(35, -8), (90, 0), (300, -4), (900, -13), (3000, -26), (9000, -46)], .8) * gust(W, 40, .65, 1.0)), rms=-18)      # l'air sur les oreilles
    save("wind_air", stereo(lambda: shape(sans_chant(bed(["vent_rafale", "vent_hiver1"], w, .9)), [(150, -30), (500, -10), (1500, 0), (4000, -5), (9000, -16), (15000, -30)], .8) * gust(W, 30, .6, 1.0)), rms=-22)      # sifflement du casque, à grande vitesse
    save("ambience", stereo(lambda: sans_chant(bed(["vent_hiver1", "vent_hiver2"], w, 2.4)) * gust(W, 6, .35, 1.0), .25), rms=-26)
    save("trees_wind", stereo(lambda: shape(sans_chant(bed(["vent_rafale", "vent_hiver2"], w, 2.0)), [(80, -18), (300, -6), (900, 0), (2500, -4), (6000, -14), (12000, -30)], .8) * gust(W, 7, .25, 1.0), .2), rms=-25)      # souffle dans les épicéas
def dull(n, t): a = src(n); return a * np.exp(-np.arange(len(a)) / SR / t)      # choc raccourci : pas de grave qui traîne
def lay(sec, *L):
    """couches (son, instant, volume, hauteur, grave, aigu)"""
    o = np.zeros(int(sec * SR))
    for n, t, v, f, lo, hi in L:
        a = n if isinstance(n, np.ndarray) else src(n); a = band(pitch(a, f), lo, hi); a = a / (np.abs(a).max() + 1e-9) * v; i = int(t * SR); a = a[:len(o) - i]; o[i:i + len(a)] += a
    return o * np.minimum(1, np.linspace(sec * 12, 0, len(o)))
def spray(sec, dens, dur=(.02, .09), pit=(.6, 1.3), fall=2.0, lo=200, hi=7000, P=None):
    """gerbe de neige qui retombe"""
    n = int(sec * SR); o = cloud(P or NEIGE, sec, dens, dur, pit, .8); return band(o, lo, hi) * np.linspace(1, 0, n) ** fall * np.minimum(1, np.linspace(0, sec * 90, n))
r5 = lambda n: "%s_00%d" % (n, rng.integers(5)); u = lambda a, b: rng.uniform(a, b)
def shots():
    for i in range(6): save("land_%d" % i, lay(.9, (dull(r5("impact_soft_heavy"), .09), 0, .75, u(.8, 1), 0, 900), (r5("footstep_snow"), 0, .8, u(.55, .75), 60, 6000), (spray(.7, 500), .015, .45, 1, 150, 8000)))
    for i in range(5):      # chute : le choc, le corps qui roule, le matériel qui s'entrechoque
        L = [(r5("impact_punch_heavy"), 0, .9, u(.7, .9), 0, 2500), (r5("footstep_snow"), 0, .8, u(.45, .6), 50, 6000), (spray(1.9, 420, fall=1.6), .02, .6, 1, 120, 7000)]; t = .16
        while t < 1.5: L += [(r5("impact_soft_medium"), t, .5 * (1 - t / 2), u(.7, 1.1), 0, 1200), (r5("footstep_snow"), t + .01, .6 * (1 - t / 2), u(.5, .8), 80, 6000), (r5("impact_plate_light" if rng.random() < .6 else "impact_wood_light"), t + u(0, .08), .16 * (1 - t / 2), u(.8, 1.4), 300, 6000)]; t += u(.14, .34)
        save("crash_%d" % i, lay(2.2, *L))
    for i in range(4):      # tronc : bois sourd, puis la neige des branches qui tombe
        save("tree_%d" % i, lay(2.0, (r5("impact_wood_heavy"), 0, .9, u(.6, .8), 0, 2500), (r5("impact_punch_medium"), .004, .6, u(.7, .9), 0, 1800), (r5("impact_plank_medium"), .02, .35, u(.7, .9), 100, 4000), (r5("footstep_grass"), .03, .4, u(.8, 1.1), 400, 8000), (spray(1.6, 300, (.05, .16), (.4, .9), 1.1, 100, 4500), .22, .5, 1, 0, 0)))
    for i in range(5): save("branch_%d" % i, lay(.8, *[(r5("footstep_grass"), k * u(.03, .06), u(.4, .9), u(.9, 1.6), 500, 9000) for k in range(5)], (spray(.6, 260, (.03, .1), (.5, 1.0), 1.4, 150, 5000), .08, .45, 1, 0, 0), (r5("impact_wood_light"), .01, .12, u(1.1, 1.6), 500, 5000)))
    for i in range(4): save("rock_%d" % i, lay(1.1, (dull(r5("impact_mining"), .12), 0, .9, u(.8, 1.1), 0, 5000), (r5("impact_plate_medium"), .004, .5, u(.8, 1.2), 300, 7000), (r5("impact_generic_light"), .0, .6, u(.6, .9), 200, 8000), (r5("impact_plate_light"), .09, .22, u(.9, 1.4), 500, 8000)))
    for i in range(4): save("wood_%d" % i, lay(1.0, (r5("impact_plank_medium"), 0, .9, u(.8, 1), 0, 5000), (r5("impact_wood_medium"), .003, .7, u(.7, .9), 0, 3000), (r5("footstep_snow"), .02, .3, u(.6, .8), 100, 5000)))
    for i in range(4): save("metal_%d" % i, lay(1.4, (r5("impact_metal_medium"), 0, .8, u(.6, .85), 100, 7000), (r5("impact_plate_medium"), .003, .7, u(.6, .8), 60, 5000), (r5("impact_punch_medium"), 0, .5, u(.7, .9), 0, 1500)))
    for i in range(4): save("flex_%d" % i, lay(.6, (r5("impact_tin_medium"), 0, .5, u(1.2, 1.6), 300, 5000), (r5("impact_wood_light"), 0, .8, u(1.1, 1.5), 200, 5000), (r5("impact_wood_light"), .055, .3, u(1.3, 1.7), 300, 5000), (r5("impact_wood_light"), .10, .14, u(1.4, 1.8), 300, 5000)))      # piquet souple : claque et vibre
    for i in range(3): save("net_%d" % i, lay(1.3, (r5("impact_soft_medium"), 0, .7, u(.6, .8), 0, 1500), *[(r5("impact_metal_light"), u(.02, .5), u(.03, .09), u(.5, .9), 700, 6000) for k in range(6)], (r5("footstep_grass"), .02, .6, u(.6, .8), 200, 5000), (spray(.9, 300), .05, .4, 1, 0, 0)))
    for i in range(6): save("pole_%d" % i, lay(.35, (dull(r5("footstep_snow"), .07), 0, .8, u(.95, 1.25), 120, 4200), (spray(.22, 420, (.012, .04), (.7, 1.2), 2.2, 300, 5000), .012, .35, 1, 0, 0)), peak=.6)      # bâton : une pointe qui s'enfonce dans la neige, aucun métal
    for i in range(3): save("jump_%d" % i, lay(.6, (spray(.45, 700, (.02, .06), (.7, 1.4), 1.3), 0, .8, 1, 200, 8000), (r5("footstep_snow"), 0, .5, u(.8, 1), 100, 6000)))
    for i in range(3):      # sapin, piquet ou skieur frôlé : aiguilles et poudre qui glissent, sans la rafale de vent (elle hurlait)
        n = int(.55 * SR); a = band(cloud(NEIGE, .55, 1500, (.01, .035), (.7, 1.3), .4), 350, 5200) * np.hanning(n) ** 1.6; save("whoosh_%d" % i, a, peak=.7)
    hall = rng.standard_normal(int(2.6 * SR)) * np.exp(-np.linspace(0, 6.5, int(2.6 * SR))); hall = band(hall, 200, 2600); hall /= np.sqrt((hall ** 2).sum())
    def far(a, lo, hi, wet): a = np.concatenate([band(a, lo, hi), np.zeros(int(2.0 * SR))]); v = a + wet * fftconvolve(a, hall)[:len(a)]; e = np.arange(len(v)) / SR; return v * np.clip((e[-1] - e) / .8, 0, 1) * np.clip(e / .03, 0, 1)
    for i, (n, f) in enumerate((("corneille1", 1.22), ("corneille2", 1.12), ("corneille3", 1.3), ("corneille4", 1.18))):
        a = pitch(src(n), f); a = np.where(gaussian_filter1d(np.abs(a), 900) > .02, a, a * .3); save("bird_%d" % i, far(a, 500, 4200, .7))
    save("bells_0", far(src("cloches") * np.clip(np.linspace(0, 6, len(src("cloches"))), 0, 1), 150, 1600, 1.0))
def rail():
    """ski sur un rail d'acier : grains de métal très courts, serrés, et la vibration du tube"""
    P = crunch(["impact_metal_light_00%d" % i for i in range(5)] + ["impact_metal_medium_00%d" % i for i in range(5)]); s = 6
    save("rail", stereo(lambda: shape(cloud(P, s, 620, (.02, .09), (.45, .9), .6) + .35 * cloud(GLACE, s, 420, (.02, .06), (.8, 1.5), .6), [(70, -16), (220, -2), (520, 0), (1100, -5), (2400, -9), (5000, -17), (10000, -34)])), rms=-21)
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
if sys.argv[1:] == ["rail"]: rail(); sys.exit()
if sys.argv[1:] == ["lieux"]: lieux(); sys.exit()
loops(); shots(); rail(); lieux()
