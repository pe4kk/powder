# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Progression : premier secteur et première légende | à définir (`monde.gd`, `chrono.gd`, `crowd.gd`, `menu.gd`) | accepté, prochain grand chantier |
| 2026-12-26 | Fluidité en Haute et Moyenne : poudreuse et station ; Très légère encore | `rocks.gd`, `parois.gd`, `decor.gd`, `terrain.gdshader`, `tests/cout*.gd` | sessions séparées `claude/poudreuse` (poudreuse) et `claude/tres-legere` (station, chargement) |
| 2026-12-26 | Tous les sons améliorés | `ski_audio.gd`, `ambiances.gd`, `sounds/` (binaire), `tools/make_sounds.py`, `tools/sons_src/` | sous-agent de la session principale ; vidéo avant/après avant installation |
| 2026-12-26 | Caméra sans bond en forêt ; petit tremplin en bas du Kilomètre Lancé | `main.gd` (caméra), `heightfield.gd` ou un relief ajouté (`core_low_*.f32`, binaire) | session principale, juste après la livraison du lot |
