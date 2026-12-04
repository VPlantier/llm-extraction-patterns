#!/usr/bin/env bash
# Extraction « refine » : les tranches sont lues dans l'ordre et le modèle
# réécrit à chaque étape des notes cumulées (notes N = f(tranche N, notes N-1)).
#
# Les notes après la tranche N sont dans travail/<série>/N.md. Les notes de
# départ sont le fichier qui précède la première tranche traitée (000.md, ou
# 011.md avec -d 12) : s'il existe, il est utilisé tel quel, ce qui permet de
# partir de notes écrites ou corrigées à la main ; sinon il est créé vide.
#
# Longueur des notes : quand les notes précédentes approchent de la limite,
# la constante LIGNES_MAX est ajoutée au prompt, et le modèle supprime alors
# les plus anciennes lignes au-delà. Elle est absente le reste du temps, pour
# ne pas inciter le modèle à remplir l'espace. Variables d'environnement :
#   LIGNES_PART   part de num_predict que les notes peuvent occuper (défaut 0.8)
#   LIGNES_SEUIL  LIGNES_MAX n'est donnée qu'à partir de cette part de la limite
#                 (défaut 0.7)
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
LIGNES_SEUIL="${LIGNES_SEUIL:-0.7}"

case "$langue" in
  fr) t_constantes="CONSTANTES"; t_extrait="EXTRAIT"; t_lignes="LIGNES_MAX"; t_notes="NOTES ACTUELLES"; t_question="QUESTION"
      vide="(aucune note pour l'instant)"
      consigne="Réécris maintenant la version complète et mise à jour des notes, au format demandé." ;;
  en) t_constantes="CONSTANTS"; t_extrait="EXCERPT"; t_lignes="MAX_LINES"; t_notes="CURRENT NOTES"; t_question="QUESTION"
      vide="(no notes yet)"
      consigne="Now rewrite the complete, updated version of the notes, in the required format." ;;
  *)  erreur "Langue invalide : $langue (fr ou en)" ;;
esac
verifier_modele "$modele" "$ici/$modele.Modelfile"
etat_materiel
preparer_serie "$travail" "$nom" "$(printf 'mode=refine\nlangue=%s\nquestion=%s' "$langue" "$question")" "$de" "$a"

# Prompt de la tranche : prompt numéro extrait notes [lignes_max].
# Les constantes : EXTRAIT=<n>, et LIGNES_MAX=<m> si lignes_max est donné.
prompt() {
  local constantes="$t_extrait=$1"
  if [ -n "${4:-}" ]; then constantes+=$'\n'"$t_lignes=$4"; fi
  prompt_complet "$t_constantes" "$constantes" "$consigne" "$t_extrait" "$2" "$t_notes" "$3" \
    "$t_question" <(printf '%s\n' "$question")
}
# Texte fixe (hors extrait et notes, constantes comprises) ; les notes relues
# sont une réponse précédente, d'où k = 2.
verifier_tranches "$modele" "$(prompt "$INDEX_BUDGET" /dev/null /dev/null "$INDEX_BUDGET" | wc -m)" 2
num_predict=$(parametre_modele "$modele" num_predict)

# Nombre maximal de lignes des notes, ou rien si les notes précédentes en sont
# encore loin. Le coût d'une ligne, en tokens, est estimé d'après les notes
# précédentes (caractères / CAR_PAR_TOKEN / lignes) ; les notes peuvent
# occuper LIGNES_PART de num_predict.
# Usage : lignes_max fichier_notes
lignes_max() {
  local n c
  n=$(grep -cE '^[[:space:]]*[*-][[:space:]]+[^[:space:]]' "$1" || true)
  [ "$n" -gt 0 ] || return 0
  c=$(wc -m < "$1")
  awk -v n="$n" -v c="$c" -v r="$CAR_PAR_TOKEN" -v np="$num_predict" \
      -v p="$LIGNES_PART" -v s="$LIGNES_SEUIL" 'BEGIN {
    m = int(np * p / (c / r / n))
    if (m < 1) m = 1
    if (n >= s * m) print m
  }'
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
  lmax=$(lignes_max "$prec")
  if [ -n "$lmax" ]; then
    echo "  Notes proches de la limite : $t_lignes=$lmax" >&2
  fi
  nouvelle=$(prompt "$i" "$f" "$prec" "$lmax" | appeler_modele "$modele")

  mots_prec=$(wc -w < "$prec")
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
