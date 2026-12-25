# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Progression : premier secteur et première légende | à définir (`monde.gd`, `chrono.gd`, `crowd.gd`, `menu.gd`) | accepté, prochain grand chantier |
| 2026-12-25 | Bâtiments, porte-skis, télésièges et cabines plus réalistes | `station.gd`, `reliefs.gd`, `main.gd` (deux lignes), `building.gdshader`, `facade.gdshaderinc`, `relief.gdshader`, `balcon.gdshader`, `ombre.gdshaderinc`, `objet.gdshader`, `models/station.glb`, `tools/make_station.py`, `data/mur_*.webp`, `tools/make_murs.py` | en cours, sur la branche `claude/friendly-johnson-vmutxm` seulement : première version bien reçue ; il veut du vrai relief : en cours, images à lui montrer avant de livrer |
| 2026-12-25 | Lumière et ombres (sous-agent) | `mood.gd`, `_beau` dans `main.gd`, shaders d'air, d'ombre et de ciel | en cours, images avant/après à montrer avant de livrer |
| 2026-12-25 | Montagnes du fond et paysage lointain (sous-agent) | décor lointain (`terrain.gd`, données du lointain, leurs outils) | en cours, images avant/après à montrer avant de livrer |
