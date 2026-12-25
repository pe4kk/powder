# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Progression : premier secteur et première légende | à définir (`monde.gd`, `chrono.gd`, `crowd.gd`, `menu.gd`) | accepté, prochain grand chantier |
| 2026-12-25 | Arbres réalistes (toutes les essences) et lumière, Haute ; optimisation | `forest.gd`, `sapin*.gdshader`, `mood.gd`, `main.gd` (lumière), `models/`, `tools/` | accepté, en cours |
| 2026-12-25 | Rochers buggés : on vole au-dessus d'un creux près d'un piton | `rocks.gd`, `skier.gd`, `heightfield.gd`, `data/cliffs.bin` | en cours (agent) |
| 2026-12-25 | Traces de ski disparues sur piste ; chutes marquées dans la poudreuse | `tracks.gd`, `neige_vive.gd`, `terrain.gdshader`, `tracks.gdshader`, `ragdoll.gd` | en cours (agent) |
| 2026-12-25 | Optimisation pour le PC sans carte graphique (Très légère et Légère, rendu simplifié), puis un peu plus beau | `aisance.gd`, `main.gd` (qualités), shaders `LEGER`, `forest.gd` ; à préciser après mesures | en cours |
