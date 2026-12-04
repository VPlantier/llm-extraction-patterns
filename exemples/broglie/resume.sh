#!/usr/bin/env bash
# Résumé, dans le style de l'auteur, de « Questions de religion et
# d'histoire » d'Albert de Broglie (tome I, Paris, Michel Lévy, 1860),
# converti en Markdown. Le résumé final est le fichier de la dernière
# tranche : travail-broglie/style/059.md (copié ici).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

# Découpage une seule fois ; relancer le script reprend le résumé là où il
# s'était arrêté.
[ -e travail-broglie/decoupage.txt ] ||
  ./decouper.sh -m resume-fr exemples/broglie/datalab-convert-bub_gb_ZbAkilBg7NQC.md travail-broglie
resume/resume.sh fr travail-broglie style "Résume ce texte dans le style de l'auteur, à la première personne, comme si l'auteur l'avait écrit lui-même."
