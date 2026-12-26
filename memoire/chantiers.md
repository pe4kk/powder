# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Progression : premier secteur et première légende | à définir (`monde.gd`, `chrono.gd`, `crowd.gd`, `menu.gd`) | accepté, prochain grand chantier |
| 2026-12-26 | Fluidité : station en Haute, Moyenne, Très légère, chargement | `decor.gd`, `vent.gd`, `skier_body.gd`, `tests/cout*.gd` | session séparée `claude/tres-legere` ; la poudreuse est finie (+ 3 à 4 %) |
| 2026-12-26 | Tous les sons améliorés | `ski_audio.gd`, `ambiances.gd`, `sounds/` (binaire), `tools/make_sounds.py`, `tools/sons_src/` | sous-agent de la session principale ; vidéo avant/après avant installation |
| 2026-12-26 | Heures de la journée : matin, midi, nuit, heure affichée | `mood.gd`, `tools/bake_sun.py`, `sun_core.png` (binaire), ciel, `loin*`, `menu.gd`, `main.gd` | session principale ; images d'abord |
