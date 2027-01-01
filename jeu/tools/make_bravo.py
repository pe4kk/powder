#!/usr/bin/env python3
"""Accords qui fêtent une figure, sounds/bravo_1..6.wav : plus elle est difficile, plus l'accord monte, s'emplit et dure. Synthétisés, stéréo 44,1 kHz.
Et tous les petits signaux (compte à rebours, porte, porte manquée, médaille, étoile, lieu trouvé), en .ogg : le même instrument partout.
Timbre de lames de bois et de voix d'air, jamais de métal ; tout en do majeur. Usage : python make_bravo.py [dossier]"""
import numpy as np, wave, os, subprocess, sys
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sounds"); rng = np.random.default_rng(11)
C = {n: 261.63 * 2 ** (d / 12) for n, d in dict(do1=-36, lab1=-28, lab2=-16, mib3=-9, lab3=-4, mib4=3, lab4=8, sib4=10, mib5=15, lab5=20, do2=-24, sol2=-17, do3=-12, sol3=-5, do4=0, mi4=4, sol4=7, do5=12, re5=14, mi5=16, sol5=19, la5=21, do6=24, mi6=28, sol6=31).items()}
def filtre(x, f, genre): return sosfilt(butter(2, f, genre, fs=SR, output="sos"), x)
def lame(f, sec, doux):
    """lame de bois frappée d'une mailloche : fondamentale longue, octave et quinte vite éteintes"""
    t = np.arange(int(SR * sec)) / SR; x = np.sin(2 * np.pi * f * t) * np.exp(-t / doux) + .28 * np.sin(2 * np.pi * 2.0 * f * t) * np.exp(-t / (doux * .35)) + .10 * np.sin(2 * np.pi * 3.0 * f * t) * np.exp(-t / .05)
    x += filtre(rng.standard_normal(len(t)), 900, "low") * np.exp(-t / .012) * .25; return x * np.minimum(1, t / .006)
def nappe(notes, sec, monte):
    """souffle chaud qui monte puis s'éteint"""
    t = np.arange(int(SR * sec)) / SR; x = sum(np.sin(2 * np.pi * f * (1 + d) * t + rng.uniform(0, 6)) + .3 * np.sin(4 * np.pi * f * (1 + d) * t) for f in notes for d in (-.0022, .0, .0025))
    return x / len(notes) / 3 * np.clip(t / monte, 0, 1) ** 1.5 * np.where(t < monte, 1, np.exp(-(t - monte) / (sec * .26)))
def salle(sec):
    t = np.arange(int(SR * sec)) / SR; return np.stack([filtre(rng.standard_normal(len(t)), 2600, "low") * np.exp(-t / (sec * .22)) * np.minimum(1, t / .015) for _ in "gd"])
def accord(nom, duree, notes, pas, doux, nappes=(), air=0.0, reverb=.16, force=.5, petit=False, debut=0.0, plus=None):
    n = int(SR * duree); m = np.zeros((2, n))
    for i, (k, v) in enumerate(notes):
        x = lame(C[k], min(duree, doux * 6), doux) * v; a = int(SR * (debut + pas * i)); c = .5 + .28 * np.sin(i * 2.1); x = x[:n - a]; m[0, a:a + len(x)] += x * np.sqrt(1 - c); m[1, a:a + len(x)] += x * np.sqrt(c)
    for k, v, monte in nappes: x = nappe([C[q] for q in k], duree, monte)[:n]; m += x * v
    if air: t = np.arange(n) / SR; e = np.exp(-((t - .45) / .32) ** 2) * air; m += np.stack([filtre(filtre(rng.standard_normal(n), 2500, "high"), 7000, "low") * e for _ in "gd"])      # neige qui retombe
    if plus is not None: m += plus[:n]
    h = salle(1.0 + duree * .35); h /= np.sqrt((h ** 2).sum(1, keepdims=True)); m += reverb * np.stack([fftconvolve(m[c], h[c])[:n] for c in (0, 1)])
    m = np.stack([filtre(c, 6500, "low") for c in m]); m *= np.minimum(1, np.arange(n)[::-1] / (SR * .25)); m *= force / np.abs(m).max()
    if petit: subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "3", "-fflags", "+bitexact", "-flags:a", "+bitexact", os.path.join(OUT, nom + ".ogg")], input=m.T.astype("<f4").tobytes(), check=True); print(nom, "%.1f s, plus fort dixième de seconde %.1f dB" % (duree, 10 * np.log10(np.convolve((m ** 2).mean(0), np.ones(4410) / 4410, "valid").max()))); return
    w = wave.open(os.path.join(OUT, nom + ".wav"), "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((m.T * 32767).astype("<i2").tobytes()); w.close()
    print("%s  %.1f s, moyenne sur 400 ms au plus fort %.1f dB" % (nom, duree, 10 * np.log10(np.convolve((m ** 2).mean(0), np.ones(17640) / 17640, "valid").max())))
accord("bravo_1", 1.3, [("sol4", .8), ("do5", 1)], .10, .22, force=.50)
accord("bravo_2", 1.8, [("do4", .5), ("mi4", .6), ("sol4", .8), ("do5", 1)], .085, .30, [(["do3", "sol3"], .20, .25)], force=.58)
accord("bravo_3", 2.8, [("do4", .6), ("sol4", .7), ("do5", .8), ("mi5", .9), ("sol5", 1)], .085, .42, [(["do3", "sol3", "mi4"], .42, .45)], .02, .22, .68)
accord("bravo_4", 4.4, [("do4", .7), ("mi4", .7), ("sol4", .75), ("do5", .8), ("mi5", .85), ("sol5", .9), ("do6", .95), ("mi6", .55)], .080, .62, [(["do2", "sol2", "do3"], .55, .55), (["mi4", "sol4", "do5"], .38, .75)], .05, .30, .80)
# légendaire : l'accord monte deux fois, la seconde plus haut, portée par une grande nappe qui s'ouvre et de la neige qui retombe
accord("bravo_5", 6.4, [("do3", .7), ("sol3", .7), ("do4", .75), ("mi4", .75), ("sol4", .8), ("do5", .85), ("mi5", .85), ("sol5", .9), ("do6", .95), ("mi6", .7), ("sol5", .5), ("do6", .55), ("mi6", .5), ("sol6", .32)], .092, .85, [(["do2", "sol2", "do3"], .70, .8), (["mi4", "sol4", "do5"], .46, 1.05), (["sol4", "re5", "mi5"], .26, 1.5)], .07, .36, .86)
# petits signaux : ronds et courts ; star.ogg est rejouée de plus en plus haut par le jeu quand on enchaîne les étoiles
accord("beep", .45, [("sol4", 1)], .1, .09, reverb=.10, force=.32, petit=True)
accord("go", .95, [("sol4", .6), ("do5", 1), ("sol5", .45)], .045, .20, reverb=.14, force=.41, petit=True)
accord("gate", .45, [("sol5", 1)], .1, .07, reverb=.12, force=.23, petit=True)
accord("miss", .60, [("mi4", .8), ("do4", 1)], .10, .10, reverb=.10, force=.45, petit=True)
accord("star", .90, [("do6", 1), ("sol5", .35)], .012, .16, air=.012, reverb=.20, force=.24, petit=True)
accord("find", 1.9, [("sol5", .8), ("do6", 1), ("mi6", .55)], .11, .28, [(["do4", "sol4"], .16, .35)], reverb=.24, force=.42, petit=True)
accord("medal", 2.3, [("sol4", .7), ("do5", .85), ("mi5", .85), ("sol5", .9), ("do6", 1)], .09, .36, [(["do3", "sol3", "mi4"], .34, .4)], reverb=.22, force=.45, petit=True)
# obsidienne (sept saltos et plus) : rien de la fête claire des autres. Une pierre tombe au fond, le souffle se retire, puis l'accord s'ouvre, sombre (la bémol), en notes de verre frotté qui finissent sur un do très haut
def verre(f, sec, monte, doux):
    """verre frotté du doigt : aucune frappe, une note presque pure qui tremble à peine"""
    t = np.arange(int(SR * sec)) / SR; p = 2 * np.pi * f * t + .9 * np.sin(2 * np.pi * 4.6 * t) * np.clip(t - .3, 0, 1) * .35
    return (np.sin(p) + .16 * np.sin(2 * p) + .05 * np.sin(3 * p)) * np.minimum(1, t / monte) ** 2 * np.exp(-np.maximum(0, t - monte) / doux)
def pierre(n):
    """masse sourde : le grave glisse vers le bas, avec assez d'octaves pour s'entendre sur un téléphone"""
    t = np.arange(n) / SR; p = 2 * np.pi * np.cumsum(C["do2"] * (1 + .9 * np.exp(-t / .05))) / SR
    x = (np.sin(p) + .55 * np.sin(2 * p) * np.exp(-t / .5) + .30 * np.sin(4 * p) * np.exp(-t / .22)) * np.exp(-t / .8) * np.minimum(1, t / .004)
    return x + filtre(rng.standard_normal(n), 420, "low") * np.exp(-t / .09) * 1.1
def obsidienne(duree=7.6):
    n = int(SR * duree); m = np.zeros(n); g = np.stack([pierre(n)] * 2) * 1.15; t = np.arange(n) / SR
    for c in (0, 1): g[c] += filtre(filtre(rng.standard_normal(n), 300, "high"), 1500, "low") * np.clip((t - .15) / .75, 0, 1) ** 2 * (t < .92) * np.clip((.92 - t) / .05, 0, 1) * .30      # le souffle se retire
    for i, (k, v) in enumerate([("mib4", .55), ("lab4", .55), ("do5", .55), ("mib5", .5), ("sol5", .46), ("do6", .40), ("sol6", .17)]):
        a = int(SR * (.95 + .17 * i)); x = verre(C[k], duree - a / SR, .16, 1.5)[:n - a] * v; w = .5 + .34 * np.sin(i * 2.4); g[0, a:a + len(x)] += x * np.sqrt(1 - w); g[1, a:a + len(x)] += x * np.sqrt(w)
    a = int(SR * .93); g[:, a:] += pierre(n - a) * .75; return g      # elle retombe une seconde fois, avec l'accord
accord("bravo_6", 7.6, [("lab2", .8), ("mib3", .7), ("lab3", .7), ("do4", .65)], .03, 1.3, [(["lab1", "lab2", "mib3"], .9, 1.5), (["do4", "mib4", "sol4"], .5, 1.9)], .05, .40, .86, debut=.93, plus=obsidienne())
