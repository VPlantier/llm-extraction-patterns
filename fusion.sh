#!/usr/bin/env bash
# Fusionne des fichiers de résultats (refine ou map-reduce) en une seule liste
# (règles détaillées dans extraction.awk).
#
# Les fichiers sont lus dans l'ordre donné (ou, pour un dossier, dans l'ordre
# naturel de leurs noms). Seuls les éléments de liste (lignes commençant par
# « * » ou « - ») sont conservés, dans l'ordre de première apparition. Dans
# NNN.md, seules les lignes marquées EXTRAIT: NNN comptent ; un élément est
# identifié par son idée générale en gras, ses précisions différentes sont
# mises à la suite (« / ») et ses VARIABLES réunies (EXTRAIT: 1-3, 5; TEMPERATURE: 10°, 10°, 20°, 50°).
# Les titres et tout autre texte sont ignorés.
# Le fichier produit reprend le titre le plus fréquent (ou celui donné par -t).
set -euo pipefail

usage() {
  echo "Usage : $0 [-t titre] [-o sortie.md] [-e nom] (dossier | fichier1.md fichier2.md ...)" >&2
  echo "  -e nom  nom de la variable du numéro d'extrait (défaut EXTRAIT ; EXCERPT en anglais)" >&2
  exit 1
}

titre=""
sortie=""
nom_ext="EXTRAIT"
while getopts "t:o:e:h" opt; do
  case "$opt" in
    t) titre="$OPTARG" ;;
    o) sortie="$OPTARG" ;;
    e) nom_ext="$OPTARG" ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[ $# -ge 1 ] || usage

if [ $# -eq 1 ] && [ -d "$1" ]; then
  mapfile -t fichiers < <(find "$1" -maxdepth 1 -type f -name '*.md' | sort -V)
else
  fichiers=("$@")
fi
[ ${#fichiers[@]} -gt 0 ] || { echo "Aucun fichier à fusionner." >&2; exit 1; }
# Ne pas relire le fichier de sortie s'il est dans le dossier fusionné.
if [ -n "$sortie" ] && [ -e "$sortie" ]; then
  for i in "${!fichiers[@]}"; do
    [ "${fichiers[$i]}" -ef "$sortie" ] && unset 'fichiers[i]'
  done
  fichiers=("${fichiers[@]}")
fi

resultat=$(gawk -v titre="$titre" -v nom_ext="$nom_ext" -f "$(dirname "${BASH_SOURCE[0]}")/extraction.awk" "${fichiers[@]}")

if [ -n "$sortie" ]; then
  printf '%s\n' "$resultat" > "$sortie"
  echo "Fusion écrite dans $sortie" >&2
else
  printf '%s\n' "$resultat"
fi
