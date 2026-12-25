# Relais de Powder

Le point de rencontre des amis qui ne sont pas sur le même wifi. Chacun se connecte au relais, et non chez l'autre : aucune box à régler.
Il fait passer les paquets sans les lire, ne garde rien des parties, et ne montre à personne l'adresse Internet des autres.
Il garde aussi la **mémoire de la neige** : les traces de ski de tous ceux qui ont joué (`neige.js`).

- `relais.js` : le programme (Cloudflare Workers, une « salle » par partie). `wrangler.toml` : sa mise en ligne.
- Dans le jeu : `jeu/scripts/relais.gd`. L'adresse du relais en service est la constante `ADRESSE` ; vide, le jeu passe par la box comme avant.
- `neige.js` : les traces, rangées par secteur de 256 m, 96 ko au plus chacun (les plus vieilles s'effacent). Une trace n'est qu'une forme dans la neige : ni nom, ni numéro de joueur, ni adresse.
  Un envoi par minute au plus et par joueur, 64 ko, vérifié point par point ; 30 demandes par minute et par adresse. Côté jeu : `jeu/scripts/memoire_neige.gd`.
- Limites : 8 joueurs par partie, 40 messages par seconde et par joueur, 4 ko par message, refusé aux pages web.
- Offre gratuite de Cloudflare (décembre 2026) : 100 000 demandes par jour, 20 messages reçus comptant pour une ; au-delà, il s'arrête jusqu'au lendemain
  et le jeu repasse par la box. Le jeu envoie environ 10 messages par seconde et par joueur.

## Mettre en ligne

```bash
cd relais && CLOUDFLARE_API_TOKEN=… npx wrangler deploy      # jeton « Edit Cloudflare Workers », jamais dans le dépôt
```

En service : `powder-relais.powder-ski.workers.dev` (depuis le 2026-12-24). Dans l'environnement cloud `powder`, la clé est ajoutée toute seule aux demandes
vers `api.cloudflare.com` : donner à `CLOUDFLARE_API_TOKEN` une valeur bidon, et `CLOUDFLARE_ACCOUNT_ID` lu par l'API.

## Essayer sur place

```bash
npx wrangler dev --local --port 8787                                                       # le relais, sur cette machine
npm i ws && node essai.mjs ws://127.0.0.1:8787                                             # numéros, limites, départs
node essai_neige.mjs http://127.0.0.1:8787                                                 # traces : gardées, doublons, secteur plein, refus (jamais sur le relais en service)
godot --headless --path ../jeu -s tests/memoire.gd -- --relais=ws://127.0.0.1:8787        # un joueur laisse des traces, un autre les reçoit
godot --headless --path ../jeu -s tests/reseau.gd -- --relais=ws://127.0.0.1:8787         # trois joueurs ; tests/amis.gd : le jeu entier
```
