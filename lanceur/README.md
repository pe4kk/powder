# Powder.exe : le jeu qui se met à jour tout seul

Un seul fichier à télécharger, une fois. À chaque lancement il regarde s'il y a du nouveau, ne prend que ce qui a changé, puis démarre le jeu.

- `lanceur.gd` : tout le programme (petit projet Godot, indépendant du jeu). Le jeu est rangé dans `%LOCALAPPDATA%\Powder` ; records et réglages restent dans leur dossier habituel.
- `publier.py` : découpe le jeu en morceaux et n'écrit que ceux qui n'ont jamais été publiés.
- `logo.svg` (le logo), `logo.ico` et `logo.png` (tirés du logo), `logo_autre.svg` (l'autre dessin, un P tracé par les skis).

## Publier une version

En une commande, une fois le travail sur `main` : `jeu/tools/en_ligne.sh DOSSIER`. Ce qu'elle fait, à la main :

```bash
godot --headless --path lanceur --import                                     # la première fois
godot --headless --path lanceur --export-release Windows /tmp/x/Powder.exe   # seulement si le lanceur a changé
LANCEUR=/tmp/x/Powder.exe jeu/tools/publier.sh DOSSIER                       # sans LANCEUR : le jeu seul
```

`DOSSIER` contient `version.json`, `paquets/` et `Powder.exe` : c'est la copie de la branche `telechargement`, lue par le lanceur (`BASE` dans `lanceur.gd`). Toujours partir de ce qui est en ligne, sinon tout est à retélécharger. Compter cinq minutes avant que GitHub montre la nouvelle version.

Le lanceur publié doit rester sous 100 Mo (limite de GitHub ; 97 Mo aujourd'hui). Changer la forme de `version.json` : les lanceurs déjà installés refusent une autre `forme` que 1, donc publier d'abord un lanceur qui lit les deux.

## Essayer sans rien mettre en ligne

Version Linux du lanceur, avec un petit serveur local : `./Powder --headless -- --base=http://127.0.0.1:8000 --essai` (installe, dit ce qu'il a fait, ne démarre pas le jeu ; `--exe` essaie aussi le remplacement du lanceur).
