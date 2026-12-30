# Reprise : ce qu'il faut savoir en arrivant d'une autre conversation

Écrit le 2026-12-30, avant que l'utilisateur range Powder dans un projet Claude (« je ne veux rien perdre »).
Le détail de chaque demande est dans `CLAUDE.md`. Supprimer ce fichier quand la liste ci-dessous est livrée.

**État** : 0.2.10 en ligne, tout est sur `main`, aucun chantier en cours. Depuis cette version, seule la mémoire a changé.

## Programme du jeudi 31 décembre, 13 h 05 (heure française)

Ne rien lancer de lourd avant : sa limite revient à 13 h. Il aura son Aspire, pas son gros PC.
Une tâche programmée, « Powder : reprise des changements », attachée à l'ancienne conversation, contient la même liste.
**Une seule conversation doit la faire** : vérifier dans `chantiers.md` et `direct.md` que personne n'a commencé.

1. Ami invisible en multijoueur, même tout près. Rien reproduit. Où regarder : `reseau.gd`, `a.corps.visible` (création, `poses` vide, moins de 1 200 m).
2. Chrono perdu trop facilement au début de l'Aiguille Rouge. Lu dans `chrono.gd` : `HORS` vaut pour toutes les pistes balisées, pas seulement celles à bosses, et compte aussi le temps en l'air. Suspect, pas prouvé.
3. Menus : chargement à chaque cran de qualité, flèches peu claires. Images à comparer avant un nouveau dessin.
4. Choix des sapins : toutes les essences aussi belles que « variés » (`main.gd` `opts.trees`, `forest.gd` `vrais`).
5. Tous les masques libres : `SkierBody.LENS`, `menu.lens_ok`, `main.gd` (affichage et message de déblocage), `Rejeu.habille`, rang Guide dans `figures.gd`.
6. Trait fin et courbe dans la neige près du skieur.
7. Élan 1,25 fois plus fort pour la vitesse seulement, et sauter doit valoir le coup : deux robots, mesurer d'abord.
8. Bosses : la forme et la manière de skier du skieur, après avoir regardé de vraies vidéos ; Refuge ; bande sans bosses au bord de Tuffes.
9. Médailles : pistes à bosses, Refuge, or plus dur sur tous les itinéraires, bronze accessible.
10. Virages et animations d'après sa vidéo : film avant/après, rien installé sans son avis.
11. Ses photos des Arcs : images avant/après, rien installé sans son avis.

Les points 1 à 7 peuvent partir en ligne avant les bosses.

## Ce qui n'est pas dans le dépôt

- Ses 15 photos des Arcs, sa photo du trait dans la neige, sa vidéo de virages (sans le son) et deux captures du rendu qui lui plaît : rangées le 2026-12-30, à sa demande, dans une page privée de son compte claude.ai, « Powder : photos de référence » (la retrouver avec `list_artifacts`, puis `list_files` et `read_file`). Photos d'origine dans `p/`, petites dans `v/`, `virages.mp4`. Jamais dans le dépôt, qui est public ; ne jamais partager cette page, des gens y sont reconnaissables. Relevés : `memoire/ultra.md` (photos) et `CLAUDE.md` (vidéo).
- Vidéos de bosses : demandées le 2026-12-30 (vue de côté surtout), pas encore reçues. YouTube est bloqué dans le cloud ; recherche de Wikimedia Commons saturée ce jour-là, à réessayer.
- L'environnement cloud `powder` (Godot, sites autorisés, clé du relais) : une nouvelle conversation doit le choisir.

## Questions en attente

- « Style de ski » au choix : il a dit « oke, jv voir », ce n'est pas un oui.
- Ami invisible : les deux avaient-ils la même version ? revient-il en rejoignant la partie ?
- Sur quelle piste ne pas sauter est-il le plus nettement gagnant ?
- Un exemple précis de ce qui « passe » à tort à Rouelles.
- Photos : sapins enneigés, ou sans neige comme ces jours-là ?
- Fluidité pas encore reçue : Ultra sur son gros PC, 0.2.9 ou plus sur l'Aspire, et le PC de son ami.
- Le logo (A ou B), et si le lanceur envoyé à un autre ami démarre chez lui.
