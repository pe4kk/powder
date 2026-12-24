# Maquettes de neige (2026-12-24), pas installées dans le jeu
Trois styles choisis par `g_neige` : 1 Cristal, 2 Velours, 3 Diamant. Ce dossier sert à les refaire ou à installer celui que l'utilisateur choisit, puis à être supprimé.
`patch.py` modifie une copie de `terrain.gdshader` et `sillage.gdshader` ; `neige_belle.gdshaderinc` contient la matière et les cristaux ; `neige_env.gd` la lumière et la poussière de diamant ; `vue.gd` et `v.sh` font les images. Déclarer `g_neige` et `g_haut` dans `project.godot`. Les chemins pointent vers un dossier de travail à recréer.
À l'installation : mesurer le coût en Haute, prévoir Moyenne et moins (la version `LEGER` n'est pas faite), bâtiments, sapins et snowpark à accorder.
