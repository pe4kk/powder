# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Snowpark (vitesse, bosses plus hautes, modules), télésièges montants où s'asseoir, forêt lointaine plus dense, tenues assorties | `parc.gd`, `tools/make_parc.py`, relief et masque (binaires), `station.gd`, `skier.gd`, `forest.gd`, `skier_body.gd` | télésièges montants testés, sur la branche `claude/friendly-johnson-vmutxm` ; forêt fusionnée et testée, même branche ; snowpark en travaux ; les trois livrés ensemble, puis les tenues |
| 2026-12-23 | Collisions : envol à 250 km/h après une chute contre un bâtiment, puis chasse à tous les bugs par des agents dans la nuit | `ragdoll.gd`, `skier.gd`, `solids.gd`, `tests/envol.gd` | envol corrigé et livré ; chasse prévue après la fusion du snowpark, des télésièges et de la forêt |
