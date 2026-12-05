#!/usr/bin/env bash
# Extraction « refine » : les tranches sont lues dans l'ordre et le modèle
# réécrit à chaque étape des notes cumulées (notes N = f(tranche N, notes N-1)).
#
# Les notes après la tranche N sont dans travail/<série>/N.md. Les notes de
# départ sont le fichier qui précède la première tranche traitée (000.md, ou
# 011.md avec -d 12) : s'il existe, il est utilisé tel quel, ce qui permet de
# partir de notes écrites ou corrigées à la main ; sinon il est créé vide.
#
# Longueur des notes : quand les notes précédentes dépassent la limite, le
# script retire lui-même les plus anciennes lignes, au début, avant de les
# donner au modèle (le modèle recopie fidèlement, mais ne supprime pas les
# lignes qu'on lui demande de supprimer). La fusion les conserve : elles sont
# dans les versions précédentes. Variables d'environnement :
#   LIGNES_PART   part de num_predict que les notes peuvent occuper (défaut 0.8)
#   LIGNES_GARDE  au-delà de la limite, part de la limite à laquelle les notes
#                 sont ramenées, pour laisser la place aux nouveaux éléments de
#                 l'extrait (défaut 0.7)
set -euo pipefail
ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ici/../lib/commun.sh"

usage() {
  cat >&2 <<EOF
Usage : $0 [-d de] [-a à] fr|en dossier_de_travail série "question"
  -d, -a  numéros de la première et de la dernière tranche (défaut : toutes)
Le dossier de travail est créé par decouper.sh.
EOF
  exit 1
}

de=""
a=""
while getopts "d:a:h" opt; do
  case "$opt" in
    d) de="$OPTARG" ;;
    a) a="$OPTARG" ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[ $# -eq 4 ] || usage
langue="$1"
travail="$2"
nom="$3"
question="$4"
modele="refine-$langue"
LIGNES_PART="${LIGNES_PART:-0.8}"
LIGNES_GARDE="${LIGNES_GARDE:-0.7}"

case "$langue" in
  fr) t_constantes="CONSTANTES"; t_extrait="EXTRAIT"; t_notes="NOTES ACTUELLES"; t_question="QUESTION"
      vide="(aucune note pour l'instant)"
      consigne="Réécris maintenant la version complète et mise à jour des notes, au format demandé." ;;
  en) t_constantes="CONSTANTS"; t_extrait="EXCERPT"; t_notes="CURRENT NOTES"; t_question="QUESTION"
      vide="(no notes yet)"
      consigne="Now rewrite the complete, updated version of the notes, in the required format." ;;
  *)  erreur "Langue invalide : $langue (fr ou en)" ;;
esac
verifier_modele "$modele" "$ici/$modele.Modelfile"
etat_materiel
preparer_serie "$travail" "$nom" "$(printf 'mode=refine\nlangue=%s\nquestion=%s' "$langue" "$question")" "$de" "$a"

# Prompt de la tranche : prompt numéro extrait notes. La constante : EXTRAIT=<n>.
prompt() {
  prompt_complet "$t_constantes" "$t_extrait=$1" "$consigne" "$t_extrait" "$2" "$t_notes" "$3" \
    "$t_question" <(printf '%s\n' "$question")
}
# Texte fixe (hors extrait et notes, constantes comprises) ; les notes relues
# sont une réponse précédente, d'où k = 2.
verifier_tranches "$modele" "$(prompt "$INDEX_BUDGET" /dev/null /dev/null | wc -m)" 2
num_predict=$(parametre_modele "$modele" num_predict)

# Nombre maximal de lignes des notes et nombre de lignes à garder au-delà,
# séparés par une espace, ou rien si les notes n'ont pas de ligne. Le coût
# d'une ligne, en tokens, est estimé d'après les notes (caractères /
# CAR_PAR_TOKEN / lignes) ; les notes peuvent occuper LIGNES_PART de
# num_predict. Au-delà, on en garde LIGNES_GARDE : le modèle peut ajouter
# plusieurs éléments par extrait.
# Usage : lignes_max fichier_notes
lignes_max() {
  local n c
  n=$(grep -cE '^[[:space:]]*[*-][[:space:]]+[^[:space:]]' "$1" || true)
  [ "$n" -gt 0 ] || return 0
  c=$(wc -m < "$1")
  awk -v n="$n" -v c="$c" -v r="$CAR_PAR_TOKEN" -v np="$num_predict" \
      -v p="$LIGNES_PART" -v g="$LIGNES_GARDE" 'BEGIN {
    m = int(np * p / (c / r / n))
    if (m < 1) m = 1
    k = int(m * g)
    print m, (k < 1 ? 1 : k)
  }'
}

# Écrit les m dernières lignes d'éléments d'un fichier de notes.
# Usage : garder_fin fichier_notes m
garder_fin() {
  grep -E '^[[:space:]]*[*-][[:space:]]+[^[:space:]]' "$1" | tail -n "$2"
}

depart="$SERIE/$(num $((DE - 1))).md"
if [ -s "$depart" ]; then
  echo "Notes de départ : $depart (existant, utilisé tel quel)" >&2
else
  echo "$vide" > "$depart"
  echo "Notes de départ : $depart (vides)" >&2
fi

for f in "${TRANCHES[@]}"; do
  i=$(indice_tranche "$f")
  prec="$SERIE/$(num $((i - 1))).md"
  suiv="$SERIE/$(num "$i").md"
  if [ -s "$suiv" ]; then
    echo "Tranche $f déjà faite, on passe" >&2
    continue
  fi
  avant_appel
  echo "Tranche $f -> $suiv" >&2

  # En cas d'échec de l'appel (réponse coupée, contexte dépassé), le script
  # s'arrête ici sans rien écrire : une reprise refera cette tranche.
  # Notes données au modèle : les notes précédentes, sans leurs plus
  # anciennes lignes si elles dépassent la limite.
  notes="$prec"
  read -r lmax lgarde <<< "$(lignes_max "$prec")" || true
  nl=$(grep -cE '^[[:space:]]*[*-][[:space:]]+[^[:space:]]' "$prec" || true)
  if [ -n "${lmax:-}" ] && [ "$nl" -gt "$lmax" ]; then
    notes="$suiv.notes"
    garder_fin "$prec" "$lgarde" > "$notes"
    echo "  Notes trop longues ($nl lignes, limite $lmax) : $((nl - lgarde)) plus anciennes lignes retirées" >&2
  fi
  nouvelle=$(prompt "$i" "$f" "$notes" | appeler_modele "$modele")

  mots_prec=$(wc -w < "$notes")
  [ "$notes" = "$prec" ] || rm -f "$notes"
  mots_new=$(echo "$nouvelle" | wc -w)
  if [ "$mots_new" -lt $((mots_prec / 2)) ]; then
    echo "  Attention : $suiv fait $mots_new mots contre $mots_prec avant, perte d'informations possible" >&2
  fi

  # Écriture puis renommage : un fichier présent est toujours complet.
  echo "$nouvelle" > "$suiv.tmp"
  mv "$suiv.tmp" "$suiv"
done
echo "Dernière version : $SERIE/$(num "$A").md" >&2

# Fusion des versions de l'intervalle : de chaque NNN.md, fusion.sh ne garde
# que les lignes mises à jour à la tranche NNN (EXTRAIT: NNN), ce qui récupère
# aussi les lignes supprimées ensuite. Les notes de départ n'en font pas
# partie : elles ne viennent d'aucune tranche de l'intervalle.
fichiers=()
for ((i = DE; i <= A; i++)); do
  fichiers+=("$SERIE/$(num "$i").md")
done
"$RACINE/fusion.sh" -e "$t_extrait" -o "$SERIE/fusion_$(num "$DE")-$(num "$A").md" "${fichiers[@]}"
