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
| 2026-12-26 | Critiques : chasse aux bugs, défauts en mouvement | rien dans `jeu/` (rapports), sauf corrections de bugs simples | sous-agents |
| 2026-12-26 | Idées choisies : radar du KL (session principale) ; sons selon l'endroit ; siège à deux et revoir son saut (sous-agents) | `chrono.gd`, `main.gd` ; `ski_audio.gd`, `sounds/` (binaire) ; `reseau.gd`, `spectateur.gd`, `skier.gd`, `station.gd` | en cours ; ensuite vent, heure qui avance, snowboardeurs |
