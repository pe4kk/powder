# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Figures qui font gagner du temps en course, réceptions un peu plus dures, médailles plus dures, marche arrière 15 % plus lente | `skier.gd`, `chrono.gd`, `slalom.gd`, `figures.gd`, `main.gd`, médailles (`data/chronos.json`) | en cours |
| 2026-12-24 | Bord de piste en vrai relief (plus de trait bleu à l'ombre), détail de la neige progressif avec la distance | `terrain.gdshader`, `cristal.gdshaderinc`, au besoin `tools/make_asperites.py` et `data/moguls.bin` | sous-agent, en cours |
