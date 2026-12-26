# Powder : mémoire du projet

Jeu de ski 3D aux **Arcs** (Savoie), fait avec Godot. Ce fichier est chargé au début de chaque
conversation Claude Code ouverte sur ce dépôt. Projet personnel : l'utilisateur oriente et teste, Claude construit.

## Tenir la mémoire à jour (obligatoire, plusieurs conversations travaillent en parallèle)

Quatre fichiers, quatre rôles :

| Fichier | Contenu | Quand l'écrire |
|---|---|---|
| `CLAUDE.md` (ici) | ce qui est vrai maintenant : règles, décisions, technique, reste à faire | dès qu'une décision, une règle ou l'architecture change |
| `memoire/chantiers.md` | qui travaille sur quoi **en ce moment** | au début et à la fin de chaque chantier |
| `memoire/direct.md` | le fil commun, en direct, des sessions qui travaillent en même temps (demandé le 2026-12-26) | en commençant, à chaque étape utile aux autres, en finissant : `memoire/direct.sh dire "sujet" "message"` |
| `memoire/journal.md` | une entrée courte par travail terminé, la plus récente en haut | dans le **même commit** que le travail |

1. **Au début** : lire ces fichiers dans leur version de `origin/main` (un script de démarrage affiche les deux derniers).
2. **Avant de coder** : inscrire son chantier dans `memoire/chantiers.md`, avec les fichiers touchés, et pousser tout de suite.
   Si un autre chantier touche les mêmes fichiers, le dire à l'utilisateur avant de commencer.
3. **À chaque demande ou remarque de l'utilisateur** qui vaut pour la suite : l'écrire ici aussitôt, sous forme de règle.
4. **À la fin** : entrée dans le journal, chantier retiré, `CLAUDE.md` corrigé si besoin, commit, push. La session est
   éphémère : ce qui n'est pas poussé est perdu.
5. Remplacer ce qui est périmé au lieu d'empiler. Ne jamais écrire de secret ni d'information personnelle : le dépôt est public.

Un script de fin de tour (`.claude/hooks/fin.sh`) rappelle à l'ordre si `jeu/` a changé sans que le journal ait suivi.

## Git

- L'utilisateur joue depuis **`main`** (GitHub Desktop → Pull origin → F5). Tout travail terminé et testé finit sur `main`.
- Avant de pousser : `git fetch origin main && git merge --no-edit origin/main`, relancer les tests si `jeu/` a changé, puis
  `git push origin HEAD:main`. Jamais de push forcé.
- **Fichiers binaires** (`jeu/data/`, `jeu/models/`, `jeu/sounds/`) : impossibles à fusionner. Une seule conversation à la fois y
  touche, annoncée dans `memoire/chantiers.md`. En cas de conflit, garder une version entière puis relancer les outils qui la produisent.
- Le dépôt pèse déjà 500 Mo : ne commiter les grosses données qu'en version finale, pas à chaque essai.
- Pas de pull request sauf demande.

## Parler à l'utilisateur

- En français, mots simples, sans jargon. Il dicte souvent : interpréter les mots mal transcrits.
- Pour un choix visuel, montrer des images à comparer (côte à côte, étiquetées), pas seulement décrire.
- Dire franchement ce qui n'a pas été testé ou ce qui marche moins bien.
- Rappeler après chaque livraison : fermer Godot, **Pull origin**, rouvrir, **F5**.
  Si GitHub Desktop refuse (« Unable to pull when changes are present ») : son Godot 4.7 a réécrit `project.godot` et les `.import`. Godot fermé, menu Branch → **Discard all changes**, puis Pull. Éviter de toucher `project.godot` sans nécessité : c'est lui qui bloque.
- Son PC : Windows, Godot 4.7, RTX 4060 Ti, écran QHD, clavier AZERTY, GitHub Desktop.

## Ce qu'il veut (décisions)

- **Direction** : « A et un peu de B », une belle balade, avec du défi chronométré facultatif. Monde ouvert, intéressant à explorer partout.
- **Style** : « un peu » celui de *Lonely Mountains: Snow Riders*, avec nos propres modèles (Blender bienvenu). Rochers pointus,
  formes nettes, rien de « mou », moderne et pas cartoon.
- **Priorités** : la descente et le skieur avant la station. La montagne très réaliste. Tout très optimisé.
- **Skieur** : tout en noir par défaut, très beau, très réaliste ; caméra proche, mais plutôt haute (demandé plusieurs fois).
- **Chutes** : indulgentes mais logiques. Il a trouvé qu'on tombait beaucoup trop.
- **Hors-piste** : poudreuse rapide et joueuse, très jolie ; quatre essences de sapins mélangées ; pentes raides bien raides.
- **Pistes** : cassure nette entre piste et hors-piste, presque plates en largeur ; bosses un peu exigeantes, pas trop.
- **Sons** : doux, avec crescendo et decrescendo selon la vitesse, y compris au freinage.
  Règle (2026-12-23) : que de la neige. Ni métal dans les virages (c'était le bâton planté), ni vent qui « hurle » (le sapin frôlé). Refaits, vidéo avant/après envoyée ; attendre s'il en trouve d'autres.
  Il écoute sur son téléphone : envoyer des vidéos mp4, un fichier HTML joint s'y ouvre en texte.
- **Interface** : messages discrets. Pas de message « tremplin », pas de porte d'arrivée, rien qui mette le jeu en pause.
  Affichage choisi le 2026-12-24, très sobre, tout en police Overpass blanche, sans cadre : vitesse seule en grand chiffre en bas à droite, nom de la figure au milieu en bas, sous les skis, puis il s'efface (seuls le nom des figures et la jauge d'élan ont une couleur), nom de la piste deux secondes à côté de la petite carte ; menu en liste simple à gauche ; réglages en texte rangé par sujet.
  L'option où l'on se trouve doit se voir au premier coup d'œil, avec des flèches de part et d'autre de la valeur. Réglages d'image : une qualité générale, plus des choix détaillés pour qui veut. Fait et livré le 2026-12-24, attendre son avis.
  Refusés (« trop ai slop », « bizarre ») : cadres et boutons gris, panneaux de station, carnet de montagne, mots géants dans le paysage.
- **Demandes du 2026-12-24** (faites et livrées, attendre son avis) : bord de piste réaliste, poudreuse un peu plus haute que la piste, coupure nette de la dameuse (pas d'ombre large et découpée) ;
  quitter un câble ou un rail (perte d'équilibre comprise) sans chute : il retombe debout ; gros saut : il se baisse et amortit, naturellement ; bâtons qui ne se téléportent jamais, surtout en gauche-droite tout droit.
- **Neige** (2026-12-24) : il la veut magnifique, qui scintille. Choisi sur maquettes : **« Cristal »**, froide et très blanche, ombres bleues, poudreuse lisse. Cristaux très fins, peu nombreux, réalistes, **de plus en plus petits avec la distance** ; jamais de gros éclats. Installée le 2026-12-24.
  Son retour (2026-12-24) : le détail doit venir **crescendo** de loin à près, jamais d'un coup ; au bord des pistes, un vrai relief de neige, jamais un trait ou une ombre bleue sans volume. Refait, attendre son avis.
- **Retour sur la neige et les bords** (2026-12-24, capture à l'appui) : le bord de piste, surtout à l'ombre, fait « une ombre sans relief », un trait bleu bizarre comme une fissure : il faut un vrai relief lisible, pas une couleur peinte. Le détail de la neige apparaît trop tard, quand on est tout près : il doit venir **crescendo**, de loin à près, sans qu'on voie où il commence.
- **Contact du skieur avec la poudreuse** (demandé le 2026-12-24) : la poudreuse elle-même est très bien, ne pas la changer ; mais « une sorte de disque » se faisait autour du personnage. Il veut un contact **très, très réaliste**, surtout en mouvement. Fait le 2026-12-25 : la neige se creuse pour de bon (`neige_vive.gd`), attendre son avis.
- **Élan visible et figures fêtées** (demandé le 2026-12-24) : une petite jauge en haut à droite pour comprendre quand on a le bonus de vitesse ; se sentir bien plus félicité pour un Triple Cork 1440 que pour un 180, par la couleur et par le son. Toujours sobre. Fait (`jauge.gd`, `Figures.niveau`, `_feter` dans `main.gd`, accords `tools/make_bravo.py`), attendre son avis.
- **Demandes du 2026-12-24 après-midi** (à respecter ; ce qui est fait est dit dans le journal) :
  l'écran **n'explique pas tout** : le nom de la piste seul (pas « Chrono · »), aucune phrase sous la jauge d'élan ; nom des figures au milieu de l'écran, plus sur le côté ;
  élan : 30 % au plus, un tiers de moins par figure, **20 s par figure, chacune son propre compte à rebours** (une nouvelle ne relance plus les anciennes) ;
  deux fois plus de pancartes sur chaque piste (une de plus dans chaque intervalle) ;
  **rochers** (gros chantier) : plus réalistes ou au moins plus compréhensibles, ne clignotent plus, neige bien posée dessus ; choisi sur maquettes : **C**, roche brute en bancs, fissurée, avec coussins de neige et fort contraste, « optimise bien comme il faut » ; fait le 2026-12-24, attendre son avis ;
  skieurs du domaine : ne s'arrêtent pas en chemin et ne disparaissent jamais d'un coup (au pire, en fondu) ; ceux du bas, dans la station, immobiles : leur donner de la vie ; fait (`tests/foule.gd` compte les apparitions et disparitions visibles : 0), attendre son avis, surtout sur le nombre de gens près des remontées (`few` dans `passants.gd`) ;
  skins, notamment de **casques** : fait, 15 casques et bonnets, 22 tenues, tous libres ; **plus de figures** à faire (un 2700 lui paraît assez facile) : fait, 111 figures (Misty, Rodeo, Rewind, Late, grabs sur V) ; règle : toute figure de la collection doit être posée par un robot (`figures_dures`, `figures_neuves`, `figures_rails`) ;
  itinéraires peu clairs (Forêt 1, Forêt 2…) : indiquer le chemin par un film transparent un peu fluo sur la neige, vert en forêt, orange ailleurs ; montrer des images d'abord. Fait : trois dessins au choix dans Réglages → « Chemin des itinéraires » (Film, Bords, Vagues, Non) ; il a choisi **Bords**, avec l'espace entre les deux « un tout petit peu éclairé » (`milieu` dans `voie.gdshaderinc`), c'est le choix de départ (`Voie.DEPART`).
- **Traces de ski** (demandé le 2026-12-24) : elles restent sur la neige, comme si des gens étaient vraiment passés ; celles des autres joueurs aussi, en multijoueur. Fait (`tracks.gd` : trois jeux de traces, les nôtres, les amis, les skieurs du domaine), attendre son avis.
- **Figures et vitesse** (réglé le 2026-12-24 après-midi) : une figure posée donne un **bonus de vitesse en %, pendant 20 s, chacune son propre compte à rebours** : 360 → 1,4 %, backflip → 2 %, plus selon la difficulté, multiplié de 1 à **1,5 selon la qualité de l'arrivée** ; additionnés, 30 % au plus, effacés par une chute (`part`, `ELAN_T`, `ELAN_MAX` dans `skier.gd`). **But** (2026-12-24) : enchaîner des figures pour monter en vitesse, puis placer « une figure de malade » : plus d'élan doit donner plus de hauteur. Fait : la vitesse sur un tremplin, et l'impulsion des jambes (`_pop`), celle-ci **pour les 2/3 seulement**. Il trouvait qu'on **s'envolait trop** (2026-12-24) : pesanteur + 5 % en l'air (`GV`), jambes 5 % moins hautes (`DETENTE`) ; tout calcul de trajectoire en l'air doit utiliser `GV`, pas `G`. Réceptions **un tout petit peu** plus dures : ce qui passait à tort, c'était de lâcher les touches n'importe quand (aide automatique, `_aide` dans `skier.gd`) ; garder la règle « toujours un moyen de se poser ». Médailles plus dures. En arrière, 15 % moins vite (`ARRIERE`).
- **Peu de monde** sur les pistes. Se téléporter partout en cliquant sur le plan.
- **Snowpark** : à sa vraie place, trois lignes. Ralenti **léger**, sur les grosses figures du snowpark seulement, jamais dans la nature.
  Demandé le 2026-12-23 : pouvoir y prendre plus de vitesse, bosses plus hautes, et remplir le vide entre les premières bosses et les rails avec des modules variés.
- **Télésièges qui montent** : pouvoir s'y asseoir en jouant, si on arrive assez bien dessus (comme dans Roblox). Trouver le juste milieu : ni automatique, ni trop difficile.
- **Neige sur la tenue** : il aime l'idée, mais réaliste : des plaques fixées au tissu, jamais des petits points qui bougent (« nuit étoilée »).
- **Tenues et personnages** : d'abord des ensembles manteau + pantalon de couleurs qui vont ensemble ; plus tard, de vrais personnages différents avec leurs modèles. Toutes les tenues sont libres pour l'instant ; un système de progression viendra peut-être plus tard.
- **Forêt au loin** : plus dense, avec des sapins plus larges au fond (il les trouve trop maigres).
- **Retours du testeur** (2026-12-23, un ami qui connaît la station ; il jouait à une version sans le snowpark), à respecter :
  bosses plus punitives (impossible de les descendre tout schuss, tout droit ; techniques comme en vrai, et slalomer entre elles est récompensé) ; bosses sur les pistes Crêtes et Tuffes ; petites aspérités sur les pistes ; bords de piste plus marqués, pour sauter dessus ;
  marquage des tremplins plus discret ; damier d'arrivée visible seulement pour la piste en cours ; jamais de virage tout seul ; skier en arrière après un 180 (on y reste, le skieur ne se retourne jamais tout seul ; un nouveau 180 remet à l'endroit) ;
  pas de figure sans vitesse ni vrai saut ; collection de figures ; médailles plus dures ; noms précis sur le plan en zoomant ;
  se poser sur les toits et les télésièges ; **au moins 40 images/s sur un PC sans carte graphique** (il en avait 15, puis 30 le 2026-12-23 au soir).
- **Deuxième retour du testeur** (2026-12-23 au soir, 19 points, tous traités et livrés le 2026-12-24 ; attendre son avis), à respecter :
  bosses plus difficiles, surtout quand on saute par-dessus en 180 ; accélération plus douce, surtout dans les bosses, et vitesse plus basse dans les bosses, pour pouvoir godiller ; types de bosses différents selon la piste (plus hautes, plus longues…) ;
  corks 15 % moins rapides ; figures bien plus dures, jusqu'au 2160 ; virages dans les bosses, sapins frôlés et autres « subjectifs » rangés à part, en **exploits**, pas en figures ;
  câbles et rails plus exigeants une fois dessus ; tremplins de neige sans marquage pour monter sur les toits et les remontées ; pouvoir s'arrêter à 0 km/h quand c'est logique ;
  téléskis avec un vrai départ et une vraie arrivée ; chrono Fond Blanc après le croisement avec Bois de l'Ours ; bouquetins qui marchent sur la neige ; bâtons cohérents ; pose correcte en schuss + saut + grab ; ne jamais s'envoler sur un caillou ;
  qualité Haute plus belle ; skis de différentes couleurs.
- **Liberté en l'air** (2026-12-23) : il se sent bridé pendant les figures. Exemple : une grosse figure lancée du télésiège du Clocheret, arrivée sur du plat, impossible de se poser à plat comme il veut. Le joueur doit commander lui-même ses rotations et sa réception ; le jeu aide, mais ne décide pas.
  Règle (2026-12-24) : il doit toujours exister un moyen de se poser, même de très haut sur du plat ; c'est seulement plus dur, il faut être bien plus dans l'axe. Le nom de la figure en bas à droite lui convient.
- **Plan** : parfaitement fluide quand on le déplace, et assez de noms dès le zoom d'ouverture.
- **Collisions** : il en trouve encore beaucoup de buguées (2026-12-23 : entré dans un bâtiment près de « Combet », envolé à 250 km/h). Il veut une chasse à tous les bugs par des agents, la nuit.
- **Points de style** : ils doivent servir à quelque chose (total gardé, rangs, récompenses visibles).
- **Progression** (choisi le 2026-12-24 parmi sept idées ; à construire après les rochers) : 1. **légendes des Arcs**, un skieur connu par secteur, qu'on croise, dont on relève le défi en le suivant sur la piste, et dont on gagne la tenue ; 2. **apprivoiser la montagne**, 5 ou 6 petits objectifs par secteur, qui se colore sur le plan, jamais rien de fermé ; 3. **skis qui changent la glisse**, différents mais pas meilleurs ; 4. **la grande descente**, du sommet en bas, notée sur 100 (difficulté, fluidité, figures, chutes) ; 6. **défis entre amis**, refaire la figure de l'autre ou course sommet-village. Pas retenus : défis du jour, jours de tempête.
  Proposé avec : pas d'argent à amasser ni de longue liste à cocher, les 22 tenues actuelles restent libres ; commencer par **un seul secteur et une seule légende**, à lui faire essayer avant le reste.
- **Élan sans limite** (2026-12-24) : il veut l'essayer pour voir si c'est vraiment un problème. Réglages → « Limite d'élan » (`elan_libre`), Oui au départ ; sur Non, les temps ne sont pas gardés. Attendre son avis, puis garder un seul des deux.
- **Fluidité** : optimiser au maximum toutes les qualités, Haute comprise, en perdant le minimum de beauté ; le but est de pouvoir embellir le jeu ensuite.
  Le joueur peut limiter ses images par seconde.
  Mesuré sur son PC (Haute, QHD, 2026-12-26 au soir, après le grand lot) : Cachette 195 images/s, poudreuse 161, forêt 127 (au pire 91), forêt dense 144, station 189 ; carte graphique 4,8 à 7,4 ms, c'est elle qui limite (le 23 : 267, 200, 182, 219, 245). But tenu : au moins 120. Peu de marge en forêt : tout ajout doit y être compensé. Un premier test à 63-90 était faux, un autre jeu tournait en fond.
- **Rendu plus réaliste** (2026-12-25) : il a vu une vidéo d'un jeu de ski très réaliste et veut s'en approcher. Maquette acceptée : « optimise ce que tu proposes un max, fais pour tous les types d'arbres ». Fait : quatre essences réalistes à toutes les distances et lumière plus vraie, en Haute seulement ; attendre son avis et son « Tester la fluidité » (but : au moins 120 images/s chez lui, même en forêt).
- **Bugs signalés le 2026-12-25** (capture) : il vole au-dessus d'un creux de neige à facettes près d'un piton, « certains rochers sont buggés » (vol corrigé le 2026-12-25, attendre son avis ; pitons en pyramide à remodeler) : ce qu'on voit doit toujours être ce sur quoi on skie ; **traces de ski sur la piste** et **chute dans la poudreuse qui laisse une trace qui correspond** (corps, glissade) : faits le 2026-12-25, attendre son avis.
- **Arbres qu'on touche** (demandé le 2026-12-25) : une vraie collision, qui correspond à l'arbre qu'on voit (tronc dur, feuillage qu'on traverse), et un feuillage qui bouge quand on passe dedans, « comme il devrait » : il plie dans le sens du passage, revient en se balançant. Fait le 2026-12-25, attendre son avis.
- **Skieur plus vivant** (demandé le 2026-12-25) : le corps réagit (jambes qui encaissent les bosses, vrai angle dans les virages, bras qui protège dans les branches, rattrapages quand il est déséquilibré) et les vêtements vivent (plis, tissu qui flotte avec la vitesse). Film avant/après accepté le 2026-12-25, avec **un noir un peu plus foncé** que dans le film ; installé, attendre son avis en jeu. La caméra est bien comme elle est : ne pas y toucher.
- **Collisions et chutes plus réalistes** (demandé le 2026-12-25) : « surtout les collisions en général » ; les chutes plus réalistes, mais **pas plus dérangeantes** : ni plus fréquentes, ni plus longues. Film avant/après d'abord. Retour sur le film (2026-12-25) : « parfois il se désarticule, son corps rentre dans lui-même » : règle, le corps ne se traverse jamais et ne plie que comme un vrai corps. Fait et livré le 2026-12-25, attendre son avis.
- **Demandes du 2026-12-25 au soir** (1 à 6 faits et livrés le soir même, attendre son avis ; le reste est dit dans le journal), dans cet ordre :
  1. **bosses** : les chutes n'y ont « pas beaucoup de sens » : on tombe « secoué par les bosses » en appuyant sur la touche avant alors qu'on est à côté du champ, ou sur du plat sans que rien ne se soit passé ; et l'on passe tout droit en alternant gauche et droite sans vrais virages. Règle : une chute a toujours une cause visible, et jamais le seul fait d'appuyer sur une touche ;
  2. **plus libre en l'air** : c'est au joueur de rater. S'il continue d'appuyer pendant un 360 après avoir fait le 180, le jeu ne doit pas arrêter la rotation à sa place ;
  3. **figures qui finissent sur un câble ou un rail** : comptées, et un peu mieux payées que sur la neige ;
  4. **« disque » autour du skieur dans les sapins** (les arbres s'effacent pour qu'on le voie) : une option pour l'enlever, dans les réglages ;
  5. **traces de ski gardées** d'une partie à l'autre, et mises en commun entre tous ceux qui ont joué, même après avoir quitté ;
  6. **bâtiments plus réalistes** : ils « font tache » dans le paysage ; de même les **porte-skis**, les **télésièges** et les **cabines** ; Son avis sur les premières images (2026-12-25) : « beaucoup mieux », mais encore plus de vrai relief ; relief **accepté sur images et livré** le 2026-12-25 au soir, attendre son avis en jeu ; règle : très détaillés **de près**, peu importe s'ils le sont moins de loin ;
  7. **lumière et ombres** : gros chantier, encore plus réaliste, tout en optimisant. Confié à un sous-agent à sa demande. Il aime la lumière d'un autre jeu de ski (capture du 2026-12-25) : soleil de face et bas, arbres éclairés par derrière, brume lumineuse qui donne la profondeur, ombres longues et bleues ; garder notre neige. Demandé ensuite (2026-12-25 au soir) : des **rayons de soleil un peu visibles**, élégants, agréables, jamais envahissants ; l'allure du ray tracing sans en être. Force choisie : entre « discrets » et « un peu plus marqués », à 70 % du côté discret. **Accepté sur images** (« c'est très bien pour les rayons », juste un peu saccadés : corrigé) et livré le 2026-12-25 au soir, attendre son avis en jeu.
  8. **montagnes du fond et paysage lointain** : plus beaux, plus réalistes (sous-agent). **Accepté sur images** (« c'est très bien ») et livré le 2026-12-25 au soir, attendre son avis en jeu.
- **Notes de lui et son ami** (2026-12-25, tard le soir ; les quatre faits et livrés, attendre leur avis) :
  1. **caméra verrouillée** : ne jamais avoir besoin du clic droit. La souris tourne la caméra sans clic, qui revient seule derrière (Réglages → Souris : quatre choix) ; à l'arrêt elle montre le bas de la pente, et passe à côté d'un mur au lieu de finir au-dessus de la tête ;
  2. **mode spectateur** : touche F, ou « Regarder tes amis skier » ; derrière l'ami, de loin ou par ses yeux ;
  3. **pseudos** : Réglages → Pseudo ; un nom de montagne au hasard tant qu'on n'a pas choisi ;
  4. **un palier au-dessus du plus haut** pour les figures : « légendaire », couleurs d'aurore boréale et accord à lui.
- **Demandes du 2026-12-26** : **touche E** : on arrive en haut du télésiège lui-même, jamais en haut de la piste du même nom (`_arrivee` dans `main.gd`, contrôle `arrivees`) ; **bosses de Tuffes** plus grosses que les autres pistes faciles (1,15 m) ; **bosses jusqu'au bord** de la piste, des deux côtés, sur toutes les pistes à bosses (règle : plus de bande lisse sur le côté ; seuls les abords des sauts, des croisements et des départs restent lisses) : faits le 2026-12-26, attendre son avis ;
  **gares de télésiège** refaites (capot moderne, ou auvent en bois pour les vieux télésièges, liste `Station.FIXES` à faire vérifier par son ami) et **contact avec la neige** (bord de piste, poudre à l'ombre, gerbe sur piste, ombre sous les skis, dameuse) : acceptés sur images et installés le 2026-12-26, attendre son avis en jeu.
- **Demandes du 2026-12-26 après-midi** : le **skieur** « déjà très bien », mais encore plus réaliste et plus détaillé ; la **neige au sol, surtout sur les pistes**, encore plus détaillée ; plusieurs agents très exigeants qui cherchent partout ce qui manque de réalisme et des **idées de choses à ajouter** : lui en rendre compte, images d'abord pour tout choix visuel.
- **Tout améliorer, même ce qui est déjà très beau** (demandé le 2026-12-26 après-midi) : arbres, poudreuse, village et le reste, « en termes de réalisme surtout », par des agents qui cherchent quoi améliorer dans chacun. Cela lève le « ne pas y toucher » de la critique et de la poudreuse ; règle qui reste : garder ce qu'il aime (Cristal, silhouette, style), montrer des images avant/après, et ne pas alourdir.
- **Idées choisies le 2026-12-26** (parmi quatorze, agent « idées ») : réalisme : 1. vent qui arrache la neige des crêtes ; 2. souffle visible dans le froid, surtout à l'arrêt ; 5. l'heure qui avance pendant les remontées (réglable, « fixe » possible) ; 6. snowboardeurs parmi les skieurs, sans ajouter de monde ; 7. sons selon l'endroit (lointains, rares, doux ; lui envoyer une vidéo mp4 avant). Pour jouer : 1. radar du Kilomètre Lancé (vitesse deux secondes, record, 229,299 km/h des Jeux de 1992) ; 4. revoir son saut (une touche, jamais automatique ni proposé à l'écran ; accepté alors que le mode photo reste refusé) ; 7. s'asseoir à côté d'un ami sur le même siège de télésiège.
  Pas choisies : cours de ski, dameuses au crépuscule, animaux à approcher, flambeaux, loup à skis, se retourner sur sa trace. Ne pas les faire sans son accord.
- **Critique visuelle** (2026-12-26, agent exigeant, planches envoyées) ; défauts réels, du plus gênant au moins gênant : 1. rochers et parois « papier découpé » (gros triangles de `cliffs.bin`, collision à refaire avec) ; 2. neige des sapins en feuilles plates de tout près (un réglage de couleur n'y change rien, essayé : il faut refaire les branches) ; 3. nuages flous (refaits le 2026-12-26) ; 4. contact du skieur, gerbe sur piste, bord de piste, poudre mauve, dameuse en labyrinthe, fenêtres allumées le jour, petits sapins sans ombre (fait le 2026-12-26).
  Déjà réussi (à améliorer seulement avec soin, images à l'appui) : montagnes du fond, crépuscule en forêt, poudreuse au soleil, sapins à moyenne distance, silhouette du skieur, cabines, façades. Parois, ciel et arbres de près refaits le 2026-12-26.
- **Sous-agents** (2026-12-25) : il laisse Claude en créer quand ça semble utile, sans lui demander. La machine ne fait qu'un rendu à la fois : deux ou trois au plus.
- **PC de son ami, sans carte graphique** (redemandé le 2026-12-25) : continuer l'optimisation, pour qu'il puisse jouer avec des graphismes « un tout petit peu au-dessus » de Très légère. Le gain sert donc à la fluidité (but 40 images/s) puis à embellir un peu Très légère, ou à rendre Légère jouable chez lui.
- **Lot du 26 décembre accepté sur bilan** (« installe tout ») et livré le soir même : skieur détaillé et souffle, neige des pistes, poudreuse, rochers et parois, arbres, village, ciel, heure qui avance, vent, snowboardeurs, revoir son saut, radar, sons de lieux, siège à deux, Très légère plus rapide. Attendre son avis en jeu.
- **Demandes du 2026-12-26 au soir** : la caméra ne doit plus bondir en forêt quand un arbre passe (seule retouche de caméra acceptée) ; un **petit tremplin assez abrupt en bas du Kilomètre Lancé**, pour de gros sauts : faits et livrés le soir même, attendre son avis ; prochain gros chantier, confié à un sous-agent : **améliorer tous les sons** (règles des sons ci-dessus toujours valables : que de la neige, doux, crescendo ; lui envoyer une vidéo mp4 avant/après).
- **Retours du 2026-12-26 au soir, après le grand lot** : **traces de ski sur les pistes** (refait le soir même, attendre son avis) : « pas cohérentes du tout » (Belvédère, capture), trop nombreuses, « overwhelming » ; règle : le **damage bien visible d'abord**, peu de traces, et chacune va quelque part, dans le sens de la descente ; il en veut **quelques-unes, qui fassent sens** (redit ensuite, fait : une à quatre descentes entières par piste, attendre son avis) ; **rochers qui « bougent » devant lui** en avançant : corrigé et livré le soir même, attendre son avis.
- **Heures de la journée** (demandé le 2026-12-26 au soir) : plus de lumières au choix, matin (9 h-10 h), midi, et la nuit ; et l'**heure affichée** quelque part, discrètement (petite, au-dessus de la carte ; Réglages → « Afficher l'heure »). « Grand bleu » correspond à 15 h 30 en mars, il lui convient tel quel. Fait le 2026-12-26 : matin 9 h 30, midi, nuit de pleine lune ; attendre son avis.
- **Refusé pour l'instant** : le mode photo.
- **Nom** : « Powder » depuis le 2026-12-23 (avant : « Les Arcs Ski »).

## Organisation du dépôt

- `jeu/` : le jeu (projet Godot, à ouvrir par `jeu/project.godot`). Sa notice complète : `jeu/README.md`.
  - `scripts/main.gd` (scène, caméra, interface, boucle), `skier.gd` (glisse, sauts, figures, rails), `skier_body.gd` (corps et tenue), `vivant.gd` (poids, retard et réflexes du corps),
    `ragdoll.gd` (chutes), `heightfield.gd` (relief), `mask.gd` (piste, forêt, bâtiments), `terrain.gd`, `loin.gd` (montagnes du fond), `forest.gd`, `rocks.gd`,
    `station.gd`, `reliefs.gd` (relief des façades proches), `crowd.gd` (autres skieurs), `passants.gd` (gens à pied, en file, en terrasse), `chrono.gd`, `slalom.gd`, `monde.gd` (lieux et étoiles), `parc.gd` (snowpark),
    `map_view.gd` et `plan.gd` (plan, pistes et noms selon le zoom), `figures.gd` (collection, exploits, points, rangs), `jauge.gd` (élan), `betes.gd` (animaux), `reseau.gd` (skier à plusieurs), `spectateur.gd` (regarder un ami) et `relais.gd` (par Internet), `skis.gd` (skis de couleurs), `casques.gd` (casques et bonnets, modèles faits par `tools/make_casques.py`), `voie.gd` (film coloré des itinéraires), `neige_vive.gd` (poudreuse qui se creuse sous les skis), `memoire_neige.gd` (traces gardées et partagées), `masquage.gd` (ne pas dessiner ce que la montagne cache), `aisance.gd` (qualités, résolution automatique, limite d'images), `menu.gd` (menus et réglages), `mood.gd` (lumières), `ski_audio.gd`, `bench.gd` (test de fluidité), `rejeu.gd` (revoir son saut), `radar.gd` (Kilomètre Lancé), `ambiances.gd` (sons de lieux), `vent.gd`, `buee.gd` (souffle), `decor.gd` (vie des villages), `boulettes.gd`, `parois.gd`.
  - `data/` : terrain et objets, produits par `tools/`. `tests/` : contrôles automatiques.
- `prototype-web/` : tout premier prototype dans le navigateur (novembre 2026). Abandonné, gardé car `jeu/tools/prepare.py` lit ses données.
- `relais/` : petit programme en ligne par lequel passent les joueurs qui ne sont pas sur le même wifi (mode d'emploi dans son README).
- `memoire/` : chantiers et journal.

## Technique

- Godot **4.5.1** dans les sessions cloud, GDScript, rendu Forward+. X = est, Z = sud, Y = haut, cap = atan2(x, z). Physique à 1/120 s, interpolée.
- Relief : `core_low_0..3.f32` = quatre quarts (NO, NE, SO, SE) d'une grille de 4096² à 2 m, x et z de −2048 à 6144.
  `core_mask_low.png` : R piste, G forêt, B Mont-Blanc, A bâtiments. **Son import doit garder `fix_alpha_border=false`**, sinon les valeurs changent autour des bâtiments.
- Relief affiché = relief de la physique. Toute forme ajoutée passe par `HeightField.height()`.
- Dans le code, lire les images par `load()` : en version exportée, les `.png` d'origine n'existent plus.
- Dossier des records : il porte encore l'ancien nom, « Les Arcs Ski » (`custom_user_dir_name` dans `project.godot`). **Ne pas le changer** : les records seraient perdus.
- `moguls.bin` (format BOS2) : bosses, aspérités et bords des pistes (marche de 27 à 57 cm), refaits par `tools/make_asperites.py data` (relançable ; part de `tools/bosses_base.bin`). La coupure du bord est dessinée au pixel dans `terrain.gdshader` : `bord()` prolonge le regard jusqu'à une vraie marche (la face disparaît derrière l'arête vue de la poudreuse), `teinte_bord()` la colore, deux versions. Les hauteurs n'ont que 256 paliers : sous 5 % de pente, ne pas s'en servir, on y voit un quadrillage.
- Changer les bosses d'une seule piste : `tools/make_asperites.py --seule=Tuffes data` (ou `--seule=bosses`, toutes les pistes à bosses) garde le reste du relief tel quel ; sans cette option, les aspérités de tout le domaine sont retirées au sort. Refaire ensuite les médailles de ces pistes.
- Réception sur la neige : jugée sur la pente générale (`base_normal`), pas sur les petits talus, sinon le bord jette de côté ; les champs de bosses gardent leur effet.
- Bosses : seul un vrai choc secoue, la bosse qui monte d'un coup sous les skis (`_moguls`, `AVALE`, `_secoue` dans `skier.gd`, seule source de « Secoué par les bosses ! ») ; `_work` ne récompense que de vrais changements de direction. En l'air, une touche tenue n'est jamais arrêtée par le jeu (`_spin`).
- Figure finie sur un câble, un siège, un rail ou un box : comptée et mieux payée (`_figure_sur`, `SUR`) ; contrôle `figures_cables`.
- Traces gardées (`memoire_neige.gd`, contrôle `memoire`) : secteurs de 256 m, 96 ko chacun, `user://neige/`, et partagées par `/neige` sur le relais (`relais/neige.js`), anonymes. Changer leur format : nouveau dossier et nouvelle route, sinon les anciennes versions du jeu les lisent mal. Ne jamais lancer `essai_neige.mjs` sur le relais en service.
- Neige vive (`neige_vive.gd`) : autour du skieur, un carré de 16 m à mailles fines remplace le sol (même shader, `#define VIVE`) et suit une image des creux, peinte tranche par tranche (`empreinte.gdshader`, `creux.gdshader`) ; valeurs jamais négatives, le rendu simplifié les perd. Le sol ordinaire plonge dessous (`Terrain.trou`). Dans ce carré, `wake.gd` et la part poudreuse de nos traces s'effacent, jamais les traces sur piste ; sillons et corps tombés sont gardés et redessinés, même profil de près et de loin (`profil.gdshaderinc`). Contrôle : `empreintes`, avec et sans écran. Affichage seulement : la physique ne change pas.
- Gerbes : la direction d'un lanceur de particules se donne dans son propre repère (`ob.inverse() * …`), sinon la neige part de travers.
- Caméra : `_derriere` place la caméra derrière quelqu'un (nous, ou l'ami regardé) ; `_regarde` et `_souris` font le regard à la souris. Contrôles : `cadrage --part=i/3 --sec=28` (voit-on le skieur et là où il va ?), `regard`, `camera`. Spectateur (`spectateur.gd`) : tout ce qui suit le joueur à l'image doit lire `_foyer()`, pas `skier.pos` ; contrôle `amis`.
- Neige « Cristal » : `cristal.gdshaderinc` (relief fin, blanc, cristaux ; détail étagé de `cr_ondes`, vu jusqu'à 2 km, au grain, chaque couche entrant avant que la précédente finisse), partagé par le sol, le sillage, le snowpark et les rochers. La neige corrige la couleur du soleil par `g_soleil` (`Mood.apply`) ; toute nouvelle neige doit l'utiliser aussi, sinon elle paraît crème à côté. Haute a tout ; Moyenne et Légère le blanc et les cristaux proches ; Très légère le blanc seulement.
- Rochers : modèles et collisions sortent ensemble de `tools/make_roches.py data` (jamais l'un sans l'autre). Au-delà de `GRAND` (3,2 m), un rocher est un « massif » à bancs et joints, sauf en Très légère (`_simple`). Le modèle fin s'arrête à `PRES_M` et ne porte pas d'ombre, des modèles plus simples s'en chargent, sinon le coût explose ; seuls les massifs et carreaux de paroi utiles partent à la carte (contrôle `tri_rochers`). Contrôles : `roches`, `cailloux`, `pose_roche`, `chutes --sorte=rochers`.
- Rochers, d'une finesse à l'autre : jamais de glissement ni de changement de taille, un fondu point par point (`rocher.gdshader`, `discard` en fin de fragment, sinon la roche pâlit). Après `make_roches.py`, toujours lancer `make_roches_loin.py data`. `PA_RELAIS` (shader) = `RELAIS` (`parois.gd`).
- Un groupe d'objets répétés (MultiMesh) à zéro exemplaire est quand même envoyé à la carte : le cacher (`Station._montre`, `Forest`).
- Relief des parois (`parois.gd`) : la même formule est écrite deux fois, `pa_relief` (image) et `Parois.relief` (glisse) ; tout changer ensemble, puis `sol`, `pose_roche`, `ecart_parois`. La roche dessinée ne doit jamais dépasser sur la neige qu'on skie. Après un changement de `cliffs.bin` : `make_bords_parois.py`, puis `make_parois.py`.
- Un shader neuf se vérifie avec une vraie image : sans écran, Godot n'annonce pas toutes ses erreurs.
- `terrain.gdshader` a une version allégée (`#ifdef LEGER`) : toute couleur changée dans l'une doit l'être dans l'autre.
- Très légère : la montagne est peinte dans une petite vue à part. Pour tout réglage de la vue 3D, passer par `aisance.vue()`, `aisance.carte()` et `aisance.coupe()`, jamais par `get_viewport()`.
- Médailles : recalées le 2026-12-24, forêt et itinéraires le 2026-12-25 (or = 5 % sous le temps des robots, qui ne font pas de figures) ; à refaire (`tools/make_medals.py`, marche à suivre en tête du fichier, environ 5 min en parallèle) dès que la glisse, les bosses, le relief ou les tracés changent.
- Qualité : chaque détail a son niveau (`Aisance.DETAILS`, lu dans `main.gd` par `_q.ombres`, `_q.sapins`…) ; ne plus écrire de code qui suppose un seul niveau. Menus : `tests/menu.gd`, à relancer après tout changement de `menu.gd`.
- Motif sur le corps du skieur : le fixer aux UV, jamais à `VERTEX`, qui suit la pose. Seules exceptions, voulues : les vagues du vent et les plis d'articulation (`ski_wear.gdshader`), calculés sur la place du point.
- Pose vivante (`vivant.gd`, lu par `SkierBody.pose`) : affichage seulement, la glisse ne la connaît pas. `viv.k` à 0 (outils, amis, autres skieurs) redonne la pose d'avant ; en rotation et en grab elle s'efface (`calme`, `gw`). Contrôle : `corps`, à comparer avec la version précédente (il signale déjà beaucoup de petits contacts).
- Le snowpark se pose en dernier sur le terrain (`tools/make_parc.py data`, relançable : il repart de `tools/parc_base.npz`). Après un changement de relief : `bake_sun.py data`, puis `make_map.py`.
- Gens du domaine : `data/gens.json` (`tools/place_gens.gd`, environ 6 min) à refaire si le relief, les pistes, les remontées ou le village changent, sinon ils ne savent plus où aller.
- Une correction de position (sortir d'un mur, remonter sur un toit) ne doit jamais devenir de la vitesse : c'était la cause des envols à 250 km/h.
- Arbres réalistes (Haute : `Forest.vrai`, `arbres.gd`, `arbre*.gdshader`) : branches et modèles par `tools/make_arbres.py`, images de loin par `tools/bake_arbres_loin.gd` (marche à suivre dans `jeu/README.md`) ; tout changement de couleur ou de forme de près oblige à refaire les images de loin. Contrôle : `tests/arbres.gd`. Les autres qualités gardent les sapins à facettes : en Très légère, les arbres réalistes coûtent 40 à 60 % de plus en forêt (essayé le 2026-12-25). Lumière commune à toutes les qualités : `_beau` puis `Mood.vraie`.
- Snowboardeurs : `Crowd.SURF` dit lesquels des 24 skieurs ; un sur cinq dans les files (`passants.gd`). `tools/bake_surf.gd` puis `tools/make_surf.py`, à refaire après tout nouveau `foule.bin`. Planche proche : pas moins de 2 200 triangles. Contrôles : `foule`, `passants`, `croisement`, `traces`.
- Sons de lieux (`ambiances.gd`, créé par `ski_audio.gd`) : un seul lieu à la fois, bruits rares jamais deux ensemble, volumes dans `FORCE`, toujours sous la glisse ; tout nouveau son d'ambiance passe par là. `make_sounds.py lieux`, contrôle `ambiances 0/3`. Un AudioStreamPlayer3D à faible volume perd ses aigus : `attenuation_filter_cutoff_hz` à 20500.
- Rejeu (`rejeu.gd`, touche B) : 20 s gardées en permanence, rejouées par un second corps ; `m.body` et `m.skier` ne sont jamais modifiés. Toute nouvelle chose visible attachée au skieur se garde dans `_prends` et se rend dans `pose` ; tout nouveau bruit d'événement s'ajoute dans `entend` et `_bruit`. Contrôle : `DUREE=400 tests/banc.sh rejeu [corps|camera]`.
- Sièges à plusieurs : heure de l'hôte (`TOP`/`TOC`, `Station._accorde`), places partagées (`SIEGE`, `Station.voisin`, `prise`). Assis pendant que le jeu attend (menu, spectateur, rejeu) : `_porte` dans `main.gd`. Contrôle : `siege_deux`. Nouveaux messages du réseau : à la fin de la liste, les anciennes versions les ignorent.
- Ciel (`sky.gdshader`) : nuages calculés à l'avance par `tools/make_ciel.py`, aucun bruit dans le shader, pas de `TIME`. `nues` dans `Mood.M` = part des cumulus (multiple de 1/18), cirrus, moutons, heure de leur lumière. Ne pas compresser ces images (cinq fois plus lent sans carte graphique). Rien de visible dans le ciel ne touche la passe `AT_CUBEMAP_PASS`. Si le soleil d'une ambiance change : `SOLEILS`, puis relancer l'outil.
- Vie des villages (`decor.gd`, `decor.gdshader`) : modèles par `tools/make_decor.py`, places par `tools/place_decor.gd` (à relancer après `gens.json`, ou si relief, pistes, remontées ou façades changent). Rien en Très légère. L'ombre vient d'un double en matière simple. Aucun banc ni bac au pied d'un mur vers lequel la neige descend (`PLATS`, `PENTE`). Contrôles : `decor`, `shaders`, `tests/cout_village.gd`.
- Poudre en l'air (`nuage.gdshader`, `jet.gdshader`) : volutes de `data/volute.png` (`tools/make_volute.py data`, import avec mipmaps), toujours blanche et bleutée, rosée seulement au crépuscule (`dore`). Ombre du panache : `_ombre_fx`, légère, jamais un rond. Boules : `boulettes.gd`, affichage seulement. Essayé et retiré : peau brillante sur la neige vierge.
- Vent des crêtes (`vent.gd`, `data/vent.bin`, `tools/make_vent.py`) : les panaches s'effacent avant de toucher la neige et quand on les regarde dans l'axe du vent.
- Matériel du skieur : `gear.glb` (détaillé, Moyenne et Haute, `tools/make_materiel.py`) et `gear_leger.glb` (`tools/make_outfit.py`), choisis par `SkierBody._fin` ; l'ombre vient toujours du modèle simple. Bas de pantalon, gants, sangles : `tools/tenue/finitions.py`. Neige collée : `givre.gdshaderinc`, fixée aux UV. Très légère : corps compact (`SkierBody.leger`).
- Bâtons : ils ont du poids (`_elan`, accélération limitée par `FOUET`), restent fixes dans le monde quand le corps se relève (`_tdir`) et butent contre la jambe. Ne jamais revenir à une simple limite de vitesse. Contrôles : `batons`, `fouet`. Souffle (`buee.gd`) : calé sur `viv.expire` et `viv.effort`, rien en Très légère.
- Neige des pistes (`tools/make_piste.py`, après `make_groom.py`) : damage net partout ; `piste_amas.png` (neige brassée) seulement devant les remontées et aux jonctions, selon `piste_etat.png`, à refaire (`make_piste.py data etat`) si relief, pistes ou remontées changent. **Jamais de motif de traces répété** (`piste_traces.png`, retirée le 2026-12-26). Les quelques traces d'avance sont des descentes entières, du haut en bas, reliées aux croisements : `data/passages.bin`, par `tools/passages_lignes.gd` puis `tools/make_passages.py` (à refaire si les pistes ou les croisements changent), lues par `_avance` dans `memoire_neige.gd`, jamais gardées ni partagées ; force `DOUX`, rien dans les bosses. Traces gardées, sur piste : les deux derniers passages d'une allée de 8 m, chacun montré en entier ou pas du tout (`ALLEE`, `PASSES` dans `memoire_neige.gd`) ; en poudreuse, toutes. `cr_rase` empêche les taches bleues au soleil rasant. Juger la neige en 1280×720 au moins.
- Ombres : le partage des zones dépend de la qualité (`_apply_options`) ; en Haute, la deuxième va jusque vers 70 m, avec fondu ; pas de fondu en Moyenne, il y est granuleux.
- Neige des branches de sapin (`make_arbres.py`) : coussins un peu au-dessus de la branche, effacés avant le bord de leur maille (`BORD`) et à moins de 3 m ; vue par-dessous, la neige doit rester visible, sinon le haut de l'arbre devient noir. Pins cembro : modèle simple et neige peinte, sans coussins (essayés : effet pop-corn). Images des arbres : jamais `high_quality` dans les `.import`. Coût : `tests/cout_arbres.gd`, toujours avec la vue 141.3,-1310.7.
- Tremplin du Kilomètre Lancé (150 m sous la première ligne du radar, au centre ; règle : on doit retomber dans la pente, jamais sur le plat) : forme ajoutée dans `data/rampes.json` (genre `saut`, lue par `HeightField.rampe`), fanions et trait par `data/kickers.json` ; `make_lowpoly_terrain.py` réécrit ce second fichier : l'y remettre.
- Caméra et arbres : `_serre` (dans `_derriere`) la rapproche en douceur, d'autant moins qu'on va vite ; rochers et murs l'arrêtent aussitôt (`dur`). Contrôle : `camera_foret`.
- Test détaillé (`loupe.gd`, bouton sous le résultat de « Tester la fluidité ») : coupe chaque partie de l'image tour à tour sur la vraie carte de l'utilisateur ; s'en servir avant toute optimisation en Haute.
- Heures de la journée (`Mood`) : une ambiance s'ajoute à la fin de `NAMES` (réglages enregistrés par numéro), `ORDRE` est l'ordre du menu, `HEURES` l'heure de chacune, `SUITE` ce que traverse la journée qui avance (1000 m de montée = 1 h ; la nuit et la mer de nuages se choisissent). Ombres des montagnes : un seul jeu d'images en mémoire, trois heures par jeu (R, V, B), dont le contenu change en place (`Mood.ombres`) ; après `bake_sun.py` ou `make_loin.py`, relancer `tools/bake_heures.py data` puis `tools/pack_heures.gd`. Nuit : la lune est à la place du soleil de grand bleu, `g_mood` = (1, 0, 1) ; tout ce qui éclaire sans lumière (particules, lueurs) doit y être baissé (`nuit`). Contrôle : `jour`.
- Radar (`radar.gd`) et heure qui avance (`Mood`, contrôle `jour`) : contrôles `radar`, `jour`. Toutes les nouveautés ensemble au hasard : `melange`.
- Coût en Haute sans carte graphique : le rendu logiciel recompile ses programmes à chaque image quand il y a beaucoup de dessins différents ; compter la peinture seule (`tests/cout_leger.gd --peinture`), une vraie carte ne paie sans doute pas le reste. `tests/perf.gd` compte ces recompilations, qui dépendent des lieux visités avant : ne pas s'y fier en Haute. Lot du 26 décembre ainsi remesuré : poudreuse + 3 à 4 %, station + 7,6 %.
- Arbres qu'on touche : `Forest.touche` (rayon du vrai tronc et part de feuillage à cet endroit, profils `TRONC` et `FEUILLE` mesurés sur les modèles, à refaire s'ils changent) sert à la glisse et aux chutes ; `Forest.passe` garde le chemin du skieur, `branches.gdshaderinc` plie les branches, ombres comprises. `rs` n'est plus la collision, seulement l'encombrement pour choisir une place libre. Contrôle : `tests/feuillage.gd`.
- Parois : après tout changement de `cliffs.bin` ou du relief, `tools/make_assises.py data` (assoit la neige sous la roche), puis `bake_sun.py`, `make_map.py` et `gens.json`. Contrôle : `tests/sol.gd`.
- Masquage (`masquage.gd`) : ce qui est derrière le relief passe sur un calque que la caméra ne regarde pas. Tout objet immobile ajouté après le démarrage doit y être inscrit (`ajoute`, puis `retire` avant de le supprimer) ; un objet qui bouge porte le repère `bouge` ou n'y est pas mis. `--tout` le coupe. Contrôle : `tests/masquage.gd`.
- Paysage lointain (`loin.gd`, `loin*.gdshader`) : au-delà de la zone skiable, maille fixe, images et 97 000 arbres faits par `tools/fetch_loin.sh` puis `tools/make_loin.py` (marche à suivre dans `jeu/README.md`). `loin_uv` (shader) et `vers_m` (outil) sont la même formule, recopiée dans `loin_arbre` et `loin_sapin` : tout changer ensemble. Tout changement de `light()` ou du seuil de soleil de `terrain.gdshader` se reporte dans les trois shaders `loin*` ; si la position du soleil change, refaire aussi leurs ombres.
- Gares, cabanes et bouts de téléski : `tools/make_gares.py models/gares.glb` (demande `bpy`), puis import. Trois sortes de modèles : détaillé (`gare.gdshader`, UV = matière et jour précalculé), `_l` simple pour le loin et Très légère, `_o` enveloppe d'ombre ; relais par `Aisance.GARE`. Les collisions restent dans `Station._hard` : tout ce qu'on peut toucher doit rester dans ces volumes. Contrôles : `telesiege`, `toits`, `masquage`, `etats`.
- Barrières et portillons des gares : pièces à part (`Station._cotes`), posées sur la neige et inclinées avec elle ; `_socle` prolonge en béton tout pied dont la neige s'éloigne. Rien de ce qui touche le sol ne se pose à la hauteur du centre de la gare. Contrôle : `gares` (`DUREE=500`).
- Spectateur assis sur un siège : notre skieur continue de monter (`spect.porte`), contrôle `amis_etats`. Première personne : l'œil reste au-dessus de la neige, contrôle `yeux`. Angle de salto affiché après la réception : `_salto_reste` dans `main.gd`, affichage seulement.
- Dameuse : `tools/make_groom.py data` (relançable, après `make_parc.py`) met G de `groom.f16` à 0,5 là où plusieurs pistes se rejoignent : le shader y efface les marques. Seuil « axe connu » : 0,25, pas 0,5.
- Ombre de contact des skis : deux `Decal` (`skier_body.gd`), seulement sur le calque `Terrain.SOL` ; plus forte ou plus large, elle fait un halo qu'il n'aime pas.
- Façades : fenêtres, volets, bois et crépi sont calculés dans `facade.gdshaderinc` (murs, balcons, relief) et leur relief est construit par `reliefs.gd`, case par case de 32 m, sur un autre cœur, seulement de près (`PORTEE`, `FIN`, `OMBRE`), en Moyenne et Haute. **Les mêmes règles sont écrites deux fois** (tirages `hachi`, travées, genres, balcons) : changer l'une sans l'autre décale les volets et les fenêtres. Affichage seulement, les collisions ne changent pas. Remontées, porte-skis : `tools/make_station.py` ; passagers : `tools/make_foule.py`.
- Lumière : `Mood.vraie` (Haute) se règle en premier ; `air.gdshaderinc` vaut pour toutes les qualités. Le relief ne projette son ombre en direct que sur les deux anneaux proches, le reste est dans `sun_core.png`.
- Rayons de soleil (`rayons.gd`, Moyenne et Haute) : `FORCE` les règle tous, `memoire` les empêche de saccader (ne pas descendre sous 0,3 s), `Mood.RAYON` donne la couleur, toujours claire. Ni accents dans les `.glsl`, ni plans proche et lointain lus dans la projection reçue par l'effet : Godot les donne faux, prendre `camera.near`.
- Mesurer un coût : alterner avant et après, dans le même programme si possible, et garder le minimum ; un seul passage se trompe de 5 à 10 %.
- Sapins de loin : `sapin_loin.gd` ; densité au fond par `Forest.DENSE` (1 par défaut, 2 plus dense). Sièges montants : réglages `PRISE` dans `skier.gd`, quais `QUAIS` dans `station.gd`.
- Essais automatiques : `Relais.coupe = true` pour ne pas aller sur Internet ; `-- --relais=ws://…` pour passer par un relais (`relais/README.md`).
- Corps qui tombe (`ragdoll.gd`) : `_joints` (limites des articulations), `_epaisseurs` (le corps ne se traverse pas), `_solids` (obstacles), `_reflexes`. Contrôle : `tests/banc.sh articulations`, à relancer après tout changement ; 0,24 défaut durable par chute le 2026-12-25 (5,3 avant).
- Après une chute filmée en mode test (`--choc`), Godot peut planter en quittant : connu, sans effet en jeu.

- Regarder le jeu : `tests/vues.sh sortie "nom:x,z,cap,ambiance,secondes,caméra[,mode[,vitesse[,nb,pas]]];…"` (vraie boucle du jeu, qualité Haute, touches simulées ; mode d'emploi en tête de `tests/vues.gd`).

### Commandes (depuis `jeu/`)

```bash
godot --headless --path . --import                                   # après tout nouvel asset, ou au premier lancement
godot --headless --path . --quit-after 20 2>&1 | grep -A3 "SCRIPT ERR\|SHADER ERR"   # le jeu compile-t-il ?
tests/banc.sh parc        # aussi : poudre bosses clics couloirs defauts departs sortie tremplins charge, monde i/2, chrono i/4, humain i/3
tests/parcours.sh         # 4 descentes et 5 slaloms en pilote automatique
. tests/env.sh; ecran -- --shot=/tmp/x.png --sim=25 --route=Belvédère,Cachette --vmax=70     # image du jeu
tools/exporter.sh         # versions Windows à envoyer (dossier exports/, non versionné)
```

L'environnement cloud **`powder`** (créé le 2026-12-23) installe au démarrage Godot (`godot`), l'affichage logiciel et numpy, scipy, pillow. Ailleurs :
`export GODOT=/chemin/vers/Godot_v4.5.1-stable_linux.x86_64`. Pas de carte graphique dans le cloud : une image prend
environ une minute, deux rendus en même temps au plus. Blender s'utilise par `pip install bpy`.

### Envoyer le jeu à des amis

`tools/exporter.sh` fabrique deux zips, sans rien à installer :
- `Powder-windows.zip` : PC avec carte graphique.
- `Powder-pc-leger.zip` : PC sans carte graphique. Même jeu, plus un `override.cfg` qui choisit le rendu simplifié de Godot ;
  la qualité démarre alors sur « Très légère », 2 à 3 fois moins chère que l'ancienne « Légère » (mesuré en rendu logiciel seulement).

Jamais essayé sur un vrai PC Windows par Claude. Un ami sans carte graphique teste (2026-12-23) : attendre son résultat de
Réglages → « Tester la fluidité ». But : 40 images/s (il en avait 15 avec l'ancienne « Légère »).

## Reste à faire

- Prochaine étape acceptée : tenues assorties (manteau + pantalon), puis vrais personnages. La chasse aux bugs qui devait passer avant est faite.
- Fluidité, pistes notées : lissage 2X en Haute (à juger sur son PC), immeubles proches et falaises encore lourds.
- Bas de Peisey-Vallandry coupés par le bord du terrain.
- Six sommets pointus atteints seulement en cliquant sur le plan.
- Fluidité à mesurer chez les deux joueurs avec la version du 2026-12-24 (« Tester la fluidité » ; la ligne « décor allégé » dit si le dernier recours s'est déclenché).
- Page web « Les Arcs Ski » : c'est l'ancien prototype du 24 novembre, pas ce jeu.

- Ses réponses du 2026-12-23 vers 23 h : continuer à **embellir la Haute** (bâtiments, rochers, ciel, skieur) ; continuer l'**optimisation, surtout « Très légère »** (30 images/s chez son ami sans carte graphique, but 40), sans abîmer le jeu ;
  snowpark (troisièmes sauts) : rapidement ; envols sur les cailloux : pas grave si très rare ; points : plus tard ; forêt vide : plus tard, avec lui, ne pas y toucher seul ; Fond Blanc et Bois de l'Ours sur le plan : libre.
- **Multijoueur** : lancé à sa demande le 2026-12-24 (balade à quelques amis d'abord) ; première version faite. Règle (2026-12-24) : on doit pouvoir jouer ensemble **sans être sur le même wifi**, quelle que soit la box. Relais **en ligne** depuis le 2026-12-24 (`relais/`, compte Cloudflare gratuit de l'utilisateur, `ADRESSE` dans `relais.gd`) ; attendre son essai avec un ami. Changer le format des échanges : augmenter `VERSION` dans `reseau.gd`. **Jeu Roblox** : l'idée lui plaît, plus tard, rien à construire sans son accord.
- **Nuit du 24** : deux tours d'agents faits (artiste, skieur, optimisation) et livrés. Restes notés par eux : parois à remodeler, Double Cork 720 encore facile pour un très bon joueur, un immeuble où l'on entrait vers (-1745, 2442), pas reproduit le 2026-12-26 en 96 essais.

Questions posées à l'utilisateur, sans réponse : le saut avec une flèche tenue qui fait un 180, largeur des couloirs, poudreuse trop
punitive ou non, avis sur les sons, difficulté des médailles, plaisir de l'Aiguille Rouge et du Grand Col, télésiège jouable.
