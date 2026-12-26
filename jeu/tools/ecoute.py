#!/usr/bin/env python3
"""Juger un son sans l'entendre. Usage : python ecoute.py [--img=dossier] fichier… (wav, ogg, mp4 ; numpy, scipy, pillow, ffmpeg)
Une ligne par fichier : durée, voies, niveau moyen ressenti (LUFS), crête (dB), centre du spectre (Hz), part au-dessus de 4 kHz (dB), largeur gauche-droite,
notes étroites et tenues (ce qui siffle, hurle ou tinte : hauteur, dépassement en dB, part du temps), motif qui revient (0 à 1, et tous les combien de secondes), clic au début ou à la fin.
Si un .csv du même nom est à côté (tests/son.gd), le volume est comparé à la vitesse. --img : spectrogramme de chacun, 20 Hz à 16 kHz, 90 dB du noir au blanc."""
import numpy as np, subprocess, sys, os, re
from scipy.signal import stft
from scipy.ndimage import median_filter, uniform_filter1d
SR = 44100
def lit(f):
    a = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, "<f4").reshape(-1, 2).astype(float); return a
def lufs(f):
    t = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", f, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr; g = lambda k: float((re.findall(k + r":\s+(-?[\d.]+|-inf)", t) or ["-99"])[-1].replace("-inf", "-99")); return g("I"), g("LRA"), g("Peak")
def notes(m):
    """une note = une bande étroite qui dépasse ses voisines (médiane sur un tiers d'octave environ) et qui dure"""
    f, t, Z = stft(m, SR, nperseg=8192, noverlap=6144); A = 20 * np.log10(np.abs(Z) + 1e-9); A = uniform_filter1d(A, 5, axis=1); k = (f > 150) & (f < 9000); d = A - median_filter(A, (61, 1)); fort = A > A[k].max() - 45; d = np.where(fort, d, 0)[k]; f = f[k]; o = []
    part = (d > 9).mean(1); q = part.copy()
    while len(o) < 3 and len(q) and q.max() > .06: i = int(q.argmax()); o.append((f[i], float(np.quantile(d[i][d[i] > 9], .8)), float(q[i]))); q[abs(f - f[i]) < 60] = 0
    return o
def motif(m):
    """le même passage qui revient : ressemblance de l'empreinte (bandes d'une demi-octave, 50 fois par seconde) avec elle-même, de 0,6 s à la moitié du son"""
    f, t, Z = stft(m, SR, nperseg=2048, noverlap=2048 - 882); P = np.abs(Z) ** 2; b = [np.log10(P[(f >= 150 * 2 ** (i / 2)) & (f < 150 * 2 ** (i / 2 + .5))].sum(0) + 1e-9) for i in range(13)]; X = np.stack(b); X = X - uniform_filter1d(X, 75, axis=1); n = X.shape[1]
    if n < 150: return 0.0, 0.0
    c = np.array([np.corrcoef(X[:, l:].ravel(), X[:, :n - l].ravel())[0, 1] for l in range(30, n // 2)]); i = int(np.nanargmax(c)); return float(c[i]), (i + 30) / 50
def image(m, f):
    from PIL import Image
    _, _, Z = stft(m, SR, nperseg=2048, noverlap=2048 - max(64, len(m) // 1100)); A = 20 * np.log10(np.abs(Z) + 1e-9); g = np.geomspace(20, 16000, 360) / SR * 2048; A = np.stack([A[max(0, int(x)):max(int(x) + 1, int(x * 1.012) + 1)].max(0) for x in g]); v = np.clip((A + 110) / 80, 0, 1)
    r = np.stack([np.interp(v, [0, .35, .7, 1], c) for c in ((8, 90, 235, 255), (10, 30, 130, 250), (30, 110, 60, 200))], -1); Image.fromarray(r[::-1].astype("uint8")).resize((1100, 360)).save(f)
def compte(f, img=None):
    a = lit(f); m = a.mean(1); I, L, P = lufs(f); S = np.abs(np.fft.rfft(m)) ** 2; q = np.fft.rfftfreq(len(m), 1 / SR); c = float(np.exp((S[1:] * np.log(q[1:])).sum() / S[1:].sum())); h = 10 * np.log10(S[q > 4000].sum() / S.sum() + 1e-12); s = (a[:, 0] - a[:, 1]) / 2; lg = float(np.sqrt((s ** 2).sum() / ((m ** 2).sum() + 1e-12)))
    pic = np.abs(m).max() + 1e-9; clic = max(np.abs(m[:8]).max(), np.abs(m[-8:]).max()) / pic; r, tr = motif(m); N = notes(m) if len(m) > 9000 else []
    print("%-18s %5.1f s  %6.1f LUFS (écart %4.1f)  crête %5.1f dB  centre %5.0f Hz  aigus %5.1f dB  largeur %.2f  motif %.2f/%.1f s  clic %.2f  notes %s" % (os.path.basename(f), len(m) / SR, I, L, P, c, h, lg, r, tr, clic, " ".join("%.0f Hz +%.0f dB %.0f%%" % (x, y, z * 100) for x, y, z in N) or "aucune"))
    if img: image(m, os.path.join(img, os.path.basename(f).rsplit(".", 1)[0] + ".png"))
    v = f.rsplit(".", 1)[0] + ".csv"
    if os.path.exists(v): vitesse(m, v)
def vitesse(m, v):
    d = np.genfromtxt(v, delimiter=";", names=True, usecols=range(6)); e = np.sqrt(uniform_filter1d(m ** 2, SR // 4)); i = np.clip((d["t"] * SR).astype(int), 0, len(e) - 1); db = 20 * np.log10(e[i] + 1e-6); k = d["sol"] > 0; o = []
    for lo in range(0, 130, 10):
        w = k & (d["kmh"] >= lo) & (d["kmh"] < lo + 10)
        if w.sum() > 8: o.append("%d:%.0f" % (lo, np.median(db[w])))
    print("    km/h : niveau dB | " + "  ".join(o) + " | plus grand saut en 0,1 s au sol : %.1f dB" % (np.abs(np.diff(db[::6])[k[::6][1:]]).max() if k.sum() > 20 else 0))
if __name__ == "__main__":
    A = [a for a in sys.argv[1:] if not a.startswith("--")]; I = next((a[6:] for a in sys.argv[1:] if a.startswith("--img=")), None)
    if I: os.makedirs(I, exist_ok=True)
    for f in A: compte(f, I)
