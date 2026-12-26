# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Progression : premier secteur et première légende | à définir (`monde.gd`, `chrono.gd`, `crowd.gd`, `menu.gd`) | accepté, prochain grand chantier |
| 2026-12-26 | Très légère encore plus fluide (PC de son ami, sans carte graphique) | `aisance.gd`, `station.gd`, `skier_body.gd`, `ski_wear.gdshader`, `main.gd` | petite carte livrée, suite en cours |
| 2026-12-26 | Skieur encore plus réaliste et détaillé | `skier_body.gd`, `ski_wear.gdshader`, `vivant.gd`, `models/` du skieur (binaire) | sous-agent, images à montrer avant livraison |
| 2026-12-26 | Neige des pistes plus détaillée | `terrain.gdshader`, `cristal.gdshaderinc`, `tracks.gd` | sous-agent, images à montrer avant livraison |
| 2026-12-26 | Rochers et parois sans « papier découpé » | `rocks.gd`, `roche*.gdshader*`, `tools/make_roches.py`, `data/cliffs*.bin` et `models/` des roches (binaires) | sous-agent, images à montrer avant livraison |
| 2026-12-26 | Critiques : chasse aux bugs, défauts en mouvement | rien dans `jeu/` (rapports), sauf corrections de bugs simples | chasse aux bugs finie, livraison en cours ; défauts en mouvement répartis entre les chantiers |
| 2026-12-26 | Idées choisies, session principale : radar du KL, heure qui avance en montant, vent sur les crêtes | `radar.gd`, `vent.gd`, `vent.gdshader`, `mood.gd`, `main.gd`, `menu.gd`, `figures.gd`, `loin.gdshader`, `data/vent.bin` (binaire) | codé et contrôlé (`radar`, `jour`), sur la branche de travail ; images à regarder puis à montrer |
| 2026-12-26 | Idées choisies, sous-agents : sons selon l'endroit ; siège à deux et revoir son saut ; souffle (avec le skieur) ; ensuite snowboardeurs | `ski_audio.gd`, `sounds/` (binaire) ; `reseau.gd`, `spectateur.gd`, `skier.gd`, `station.gd` | sons prêts (accord au bilan) ; siège à deux, revoir son saut et souffle en cours |
| 2026-12-26 | Arbres encore plus réalistes, surtout de près | `arbres.gd`, `arbre*.gdshader`, `forest.gd`, `tools/make_arbres.py`, `models/arbres_*` (binaires) | sous-agent, images d'abord |
| 2026-12-26 | Village et bâtiments encore plus réalistes | `facade.gdshaderinc`, `building.gdshader`, `reliefs.gd`, `station.gd` (décor), `passants.gd` | session séparée, branche `claude/village` (avec `decor.gd`, `data/decor.bin`, `models/decor.glb`) ; images d'abord |
| 2026-12-26 | Ciel et nuages plus réalistes | `sky.gdshader`, `mood.gd` (ciel seulement), `air.gdshaderinc` (mer de nuages) | session séparée, branche `claude/ciel-nuages` ; images d'abord |
| 2026-12-26 | Snowboardeurs parmi les skieurs | `crowd.gd`, `passants.gd`, `foule*.gdshader*`, `tools/make_foule.py`, `tools/bake_foule.gd`, `models/` de la foule (binaire) | prêts, réunis sur la branche de travail ; attendent son accord au bilan |
| 2026-12-26 | Poudreuse encore plus réaliste | `neige_vive.gd`, `wake.gd`, `sillage.gdshader`, `nuage.gdshader`, `jet.gdshader`, parties hors-piste de `terrain.gdshader` et `cristal.gdshaderinc` (les parties piste sont à la neige des pistes) | session séparée, branche `claude/poudreuse` ; images d'abord |
