# Test du mode resume : Broglie, *Questions de religion et d'histoire*

## Le livre

J'ai volontairement choisi un livre qu'il ne me viendrait jamais à l'idée de lire.
Albert de Broglie, *Questions de religion et d'histoire*, tome I, Paris, Michel
Lévy frères, 1860 : un recueil d'essais sur la religion, la liberté et l'histoire
de France (le tiers état, la monarchie, la Révolution).

Le livre vient d'archive.org (identifiant `bub_gb_ZbAkilBg7NQC`,
<https://archive.org/details/bub_gb_ZbAkilBg7NQC>). Il a été converti en Markdown
avec datalab (environ 590 000 caractères). Le fichier converti n'est pas versionné :
pour refaire le test, le placer ici sous le nom
`datalab-convert-bub_gb_ZbAkilBg7NQC.md`.

## Le test

`resume.sh` découpe le livre en 59 tranches de 10 700 caractères au plus, puis
le résume avec la demande :

> Résume ce texte dans le style de l'auteur, à la première personne, comme si
> l'auteur l'avait écrit lui-même.

Le résumé final, `059.md`, est celui de la dernière tranche.

- Modèle : `resume-fr` (gemma4:12b, `num_ctx` 12 288), sur une carte graphique de
  8 Go qui ne contient pas tout le modèle (39 couches sur 49).
- Temps d'exécution : 19 minutes pour les 59 tranches (84 appels au modèle, dont
  25 condensations du résumé), découpage compris.
- Résultat : le résumé reste sous 650 mots tout au long, et à la première personne,
  sauf sa dernière phrase, qui repasse à « L'auteur ».
