// Essai du relais : node essai.mjs ws://127.0.0.1:8787   (npm i ws ; node ≥ 20)
import WebSocket from "ws";
const U = process.argv[2]; let mal = 0;
const ok = (c, t) => { console.log("RELAIS", c ? "ok    " : "DÉFAUT", t); if (!c) mal++; };
const dort = (ms) => new Promise((r) => setTimeout(r, ms));
function va(ou, o = {}) {
  return new Promise((r) => {
    const w = new WebSocket(U + ou, o); w.recus = []; w.fin = 0;
    w.on("message", (d) => { if (!w.n) { w.n = d[2]; w.code = d.subarray(3).toString(); r(w); } else w.recus.push([...d]); });
    w.on("close", (c) => { w.fin = c; }); w.on("error", () => {}); w.on("unexpected-response", (_q, s) => r({ refus: s.statusCode }));
  });
}
const h = await va("/ouvrir"); ok(h.n === 1 && /^[2-9A-HJ-NP-Z]{6}$/.test(h.code), "salle ouverte " + h.code);
const L = []; for (let i = 0; i < 7; i++) L.push(await va("/salle/" + h.code));
ok(L.every((w) => w.n > 1) && new Set(L.map((w) => w.n)).size === 7, "sept amis, sept numéros");
ok((await va("/salle/" + h.code)).refus === 429, "le neuvième joueur est refusé");
ok((await va("/salle/222222")).refus === 404 && (await va("/salle/abc")).refus === 404, "salle inconnue refusée");
ok((await va("/ouvrir", { headers: { Origin: "https://exemple.fr" } })).refus === 403, "page web refusée");
L[0].send(Buffer.from([0, L[1].n, 7, 8])); await dort(300);
ok(L.slice(2).every((w) => w.recus.length === 1 && w.recus[0].join() === [L[0].n, 7, 8].join()) && h.recus.length === 1 && !L[1].recus.length && !L[0].recus.length, "à tous sauf un, signé par le relais");
L[2].send(Buffer.from([1, 0, 9])); await dort(200); ok(h.recus.length === 2 && L[3].recus.length === 1, "à un seul");
L[3].send("texte"); L[4].send(Buffer.alloc(5000)); await dort(300); ok(L[3].fin === 1008 && L[4].fin === 1008, "texte et message trop gros : exclus");
for (let i = 0; i < 400; i++) L[5].send(Buffer.from([0, 0, 1])); await dort(600); ok(L[5].fin === 1008 && L[6].recus.length < 100, `inondation : exclu après ${L[6].recus.length} messages`);
ok(h.recus.filter((m) => m[0] === 0 && m[1] === 2).length === 3, "celui qui invite apprend les trois départs");
const t = []; for (let i = 0; i < 100; i++) { const a = performance.now(); const k = L[6].recus.length; h.send(Buffer.concat([Buffer.from([0, 0]), Buffer.alloc(700)])); while (L[6].recus.length === k) await dort(1); t.push(performance.now() - a); await dort(90); }
t.sort((a, b) => a - b); ok(t[98] < 500, `trajet : moitié sous ${t[50].toFixed(0)} ms, pire ${t[99].toFixed(0)} ms`);
const t0 = Date.now(); h.terminate(); while (L[0].readyState < 2 && Date.now() - t0 < 20000) await dort(50); await dort(200); ok(L[0].readyState >= 2 && L[6].readyState >= 2, `celui qui invite disparaît : la partie se ferme en ${((Date.now() - t0) / 1000).toFixed(1)} s`);
ok((await va("/salle/" + h.code)).refus === 404, "son code ne marche plus");
console.log("RELAIS bilan :", mal, "défauts"); process.exit(mal ? 1 : 0);
