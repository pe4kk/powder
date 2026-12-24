# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Bord de piste en vrai relief (plus de trait bleu à l'ombre), détail de la neige progressif avec la distance | `terrain.gdshader`, `cristal.gdshaderinc`, au besoin `tools/make_asperites.py` et `data/moguls.bin` | sous-agent, en cours |
| 2026-12-24 | Affichage (nom de piste seul, figures au milieu), élan 30 % / 20 s indépendantes, pancartes doublées, plus de figures | `main.gd`, `jauge.gd`, `skier.gd`, `figures.gd`, jalons | en cours |
| 2026-12-24 | Rochers : clignotement, neige dessus, maquettes à proposer | `rocks.gd`, matières et modèles des rochers | sous-agent |
| 2026-12-24 | Skieurs du domaine : plus de disparition d'un coup, vie dans la station | `crowd.gd` | sous-agent |
| 2026-12-24 | Casques et skins ; film coloré sur les itinéraires (Forêt 1…), maquettes à proposer | `skier_body.gd`, `monde.gd`, nouveau fichier pour le film | ensuite |
