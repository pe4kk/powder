# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-31 | Reprise du programme de jeudi (memoire/reprise.md, points 1 à 11) | tout `jeu/`, binaires compris (bosses, médailles) | points 1 à 7 livrés (0.2.11), bosses en cours |
| 2026-12-31 | Ultra : beauté et fluidité (branche `claude/project-thread-gzq5xv`) | `forest.gd`, `arbres.gd`, `_ultra` dans `main.gd`, shaders `arbre*`, `terrain`, `nuage`, `arbres_ultra.bin`, `paquets.png` | cinquième essai et rochers corrigés sur `main` (0.5.9) ; attendre son avis en jeu et sa fluidité |
| 2026-12-31 | Reprise du programme de jeudi (memoire/reprise.md, points 1 à 11) | tout `jeu/`, binaires compris (bosses, médailles) | points 1 à 9 livrés (0.3.0) ; virages et photos en cours (images d'abord) |
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Progression : premier secteur et première légende | à définir (`monde.gd`, `chrono.gd`, `crowd.gd`, `menu.gd`) | accepté, prochain grand chantier |
| 2027-01-01 | Slalom et chronos : trouver ce qui cloche, corriger (branche `claude/project-thread-d0anns`) | `slalom.gd`, `chrono.gd`, panneau du chrono et slalom dans `main.gd`, `data/ghost.json`, `data/chronos.json` | mesures en cours |
| 2027-01-01 | Virages toujours vifs : la glisse en virage (branche `claude/project-thread-6f89j0`) | `step` dans `skier.gd` (partie au sol, virage seulement), `_steer_axis` dans `main.gd`, `tests/ressenti.gd`, puis médailles (`data/chronos.json`) | mesures en cours |
| 2027-01-01 | Snowpark : espacer les modules qui s'empilent (branche `claude/project-thread-j9ibmt`) | `make_parc.py`, `parc.json`, `parc.gd`, et les binaires que l'outil réécrit (`core_low_*`, masque, `groom`, `forest`, `rocks`, `cliffs`), autour du parc seulement | mesures faites, disposition en cours |
| 2027-01-01 | Façon de skier dans les bosses (branche `claude/project-thread-ifui1h`) | `skier_body.gd` (pose `bosse`), `_update_body` dans `main.gd`, `_moguls` et virages en bosses dans `skier.gd` | formes livrées (0.8.1), vidéos en cours d'étude |
| 2027-01-01 | Falaises en vrais rochers scannés, Ultra seulement (branche `claude/project-thread-u655eh`) | `rocks.gd`, nouveau `scan.gdshader`, `tools/make_scans.py`, `data/scans*` ; lecture seule de `rocks.f32` et `cliffs.bin` | accepté sur images le 2027-01-01, fabrication en cours |
