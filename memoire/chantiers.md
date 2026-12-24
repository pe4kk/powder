# Chantiers en cours

Une ligne par conversation qui travaille sur le jeu. L'ajouter avant de commencer, la retirer une fois le travail sur `main`.
Une ligne de plus de deux jours est sans doute oubliée : vérifier avec l'utilisateur avant de l'ignorer.

| Depuis | Chantier | Fichiers touchés (binaires compris) | Où ça en est |
|---|---|---|---|
| 2026-12-23 | Tenues assorties (manteau + pantalon), puis personnages | `skier_body.gd`, `ski_wear.gdshader`, `monde.gd` | accepté, prochain chantier ; la chasse aux bugs est finie |
| 2026-12-24 | Multijoueur (balade entre amis) ; affichage et menus à redessiner (propositions d'abord) | nouveau `reseau.gd`, `main.gd`, `menu.gd` | première version du multijoueur livrée le 2026-12-24, à essayer entre deux maisons ; première série d'affichages refusée, sauf le chiffre de vitesse ; affichage sobre, menus et choix d'image détaillés livrés, attendre son avis |
| 2026-12-24 | Bords de piste plus vrais et plus marqués ; quitter un câble ou un rail debout ; amorti à la réception ; bâtons qui sautent | `terrain.gdshader`, `heightfield.gd`, peut-être `moguls.bin` (`make_asperites.py`), `skier.gd`, `skier_body.gd` | en cours |
