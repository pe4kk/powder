// Mémoire de la neige : les traces laissées par tous ceux qui ont joué, rangées par secteur de 256 m (32 × 32). Voir jeu/scripts/memoire_neige.gd.
//   GET  /neige?s=12,13   jusqu'à 9 secteurs : pour chacun, [secteur u16, longueur u32, passages…]
//   POST /neige           [secteur u16, passage]… : ajoutés au bout ; un secteur plein perd ses plus vieux passages
// Un passage : [numéro u32, minutes depuis 2026 u32, points u16, 0 u16] puis 14 octets par point. Que des formes de traces : ni nom ni adresse n'est gardé.
import { DurableObject } from "cloudflare:workers";

const SECTEURS = 1024, TETE = 12, PT = 14, MAX_PTS = 600;
const PLEIN = 96 * 1024;         // octets par secteur
const CORPS = 64 * 1024;         // octets par envoi
const ECART = 6.5 / (320 / 65535); // entre deux points, au plus 6,5 m
const PAR_MIN = 30;              // envois et lectures par minute et par adresse, avec une réserve de trois minutes

export class Neige extends DurableObject {
  jetons = new Map();            // en mémoire seulement, vidé dès que l'objet s'endort

  constructor(ctx, env) {
    super(ctx, env); this.sql = ctx.storage.sql;
    this.sql.exec("CREATE TABLE IF NOT EXISTS secteurs (id INTEGER PRIMARY KEY, b BLOB NOT NULL)");
  }

  lis(s) { const l = this.sql.exec("SELECT b FROM secteurs WHERE id = ?", s).toArray(); return l.length ? new Uint8Array(l[0].b) : new Uint8Array(0); }

  async fetch(req) {
    if (!this.debit(req.headers.get("CF-Connecting-IP") ?? "")) return new Response("", { status: 429 });
    if (req.method === "GET") {
      const s = [...new Set((new URL(req.url).searchParams.get("s") ?? "").split(",").filter((v) => /^\d{1,4}$/.test(v)).map(Number))].filter((v) => v < SECTEURS).slice(0, 9);
      if (!s.length) return new Response("", { status: 400 });
      const l = s.map((v) => this.lis(v)), o = new Uint8Array(l.reduce((n, b) => n + 6 + b.length, 0)), d = new DataView(o.buffer);
      let k = 0;
      l.forEach((b, i) => { d.setUint16(k, s[i], true); d.setUint32(k + 2, b.length, true); o.set(b, k + 6); k += 6 + b.length; });
      return new Response(o, { headers: { "Content-Type": "application/octet-stream" } });
    }
    if (req.method !== "POST") return new Response("", { status: 405 });
    if (+(req.headers.get("Content-Length") ?? CORPS + 1) > CORPS) return new Response("", { status: 413 });
    const b = new Uint8Array(await req.arrayBuffer());
    const l = b.length <= CORPS ? decoupe(b) : null;
    if (!l) return new Response("", { status: 400 });
    const t = Math.floor((Date.now() - Date.UTC(2026, 0, 1)) / 60000), par = new Map();
    for (const [s, p] of l) { new DataView(p.buffer, p.byteOffset).setUint32(4, t, true); par.set(s, [...(par.get(s) ?? []), p]); }      // l'heure est celle du relais
    for (const [s, neufs] of par) {
      const tous = [...passages(this.lis(s)), ...neufs], vus = new Set(), g = [];
      let n = 0;
      for (let i = tous.length - 1; i >= 0; i--) {                                        // les plus récents d'abord
        const id = numero(tous[i]);
        if (n + tous[i].length > PLEIN) break;
        if (!vus.has(id)) { vus.add(id); g.push(tous[i]); n += tous[i].length; }
      }
      const o = new Uint8Array(n); let k = 0;
      for (const p of g.reverse()) { o.set(p, k); k += p.length; }
      this.sql.exec("INSERT OR REPLACE INTO secteurs (id, b) VALUES (?, ?)", s, o);
    }
    return new Response("");
  }

  debit(qui) {
    const t = Date.now(), j = this.jetons.get(qui) ?? { q: PAR_MIN * 3, t };
    j.q = Math.min(PAR_MIN * 3, j.q + ((t - j.t) * PAR_MIN) / 60000) - 1; j.t = t;
    if (this.jetons.size > 5000) this.jetons.clear();
    this.jetons.set(qui, j);
    return j.q > 0;
  }
}

const numero = (p) => new DataView(p.buffer, p.byteOffset).getUint32(0, true);

function* passages(b) {
  const d = new DataView(b.buffer, b.byteOffset, b.length);
  for (let k = 0; k + TETE <= b.length; ) { const l = TETE + d.getUint16(k + 8, true) * PT; yield b.subarray(k, k + l); k += l; }
}

// un envoi mal formé est refusé en entier
function decoupe(b) {
  const d = new DataView(b.buffer, b.byteOffset, b.length), l = [];
  let k = 0;
  while (k < b.length) {
    if (k + 2 + TETE > b.length) return null;
    const s = d.getUint16(k, true), n = d.getUint16(k + 10, true), fin = k + 2 + TETE + n * PT;
    if (s >= SECTEURS || n < 2 || n > MAX_PTS || fin > b.length || !d.getUint32(k + 2, true) || d.getUint16(k + 12, true)) return null;
    for (let i = 1, q = k + 2 + TETE + PT; i < n; i++, q += PT) if (Math.hypot(d.getUint16(q, true) - d.getUint16(q - PT, true), d.getUint16(q + 2, true) - d.getUint16(q + 2 - PT, true)) > ECART) return null;
    l.push([s, b.slice(k + 2, fin)]); k = fin;
  }
  return l.length ? l : null;
}
