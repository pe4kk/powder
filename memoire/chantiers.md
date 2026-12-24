# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, après la chasse aux bugs |
| 2026-12-23 | Collisions : envol à 250 km/h après une chute contre un bâtiment, puis chasse à tous les bugs par des agents dans la nuit | `ragdoll.gd`, `skier.gd`, `solids.gd`, `tests/envol.gd` | envol corrigé et livré ; chasse par domaines lancée le soir du 2026-12-23 |
| 2026-12-23 | Deuxième retour du testeur (19 points, liste dans `CLAUDE.md`), à finir dans la nuit | `skier.gd`, `skier_body.gd`, `figures.gd`, `menu.gd`, `monde.gd`, `station.gd`, `main.gd`, shaders, `moguls.bin`, relief, `chrono` et médailles (binaires) | en cours : bosses, arrêt, liberté en l'air, skis de couleurs, qualité Haute faits sur la branche `claude/friendly-johnson-vmutxm` ; rampes et les six lots de la chasse réunis ; contrôles repassés ; tour 1 d'agents en cours (skieur et optimisation réunis, contrôles en cours ; l'artiste travaille), puis tour 2, médailles, livraison |
| 2026-12-24 | Multijoueur (balade entre amis) ; affichage et menus à redessiner (propositions d'abord) | nouveau `reseau.gd`, `main.gd`, `menu.gd` | première version du multijoueur sur la branche ; trois propositions d'affichage envoyées en images, attendre son choix |
