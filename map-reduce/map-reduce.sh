#!/usr/bin/env bash
# Extraction « map-reduce » : chaque tranche est traitée isolément (map), sans
# que les résultats des étapes précédentes soient renvoyés au modèle ; les
# réponses sont ensuite mises à la suite (reduce), chacune sous un titre
# « ## Extrait n ».
#
# La réponse pour la tranche N est dans travail/<série>/N.md, le résultat de
# l'intervalle dans travail/<série>/final_<de>-<à>.md.
#
# Chaque élément est un titre « ### » suivi d'un paragraphe : une liste incite
# le modèle à être bref. La longueur des paragraphes n'est pas limitée : elle
# suit la question. Comme en resume, si la réponse est coupée par num_predict
# (ou, si PARAGRAPHE_MOTS est donné, si un paragraphe le dépasse de plus de
# 10 %), la tranche est relancée avec la constante PARAGRAPHE_MAX=<n>
# (PARAGRAPH_MAX en anglais), en mots : d'abord PARAGRAPHE_MOTS, ou à défaut
# PARAGRAPHE_RELANCE, puis réduite de 20 % à chaque essai, jusqu'à
# PARAGRAPHE_ESSAIS relances. Le script garde la réponse dont le plus long
# paragraphe est le plus court ; si toutes ont été coupées, il s'arrête.
#
# Variables d'environnement :
#   PARAGRAPHE_MOTS     longueur maximale d'un paragraphe, en mots (défaut : aucune)
#   PARAGRAPHE_RELANCE  PARAGRAPHE_MAX de la première relance d'une réponse
#                       coupée, sans PARAGRAPHE_MOTS (défaut 100)
#   PARAGRAPHE_ESSAIS   nombre maximal de relances (défaut 3)
set -euo pipefail
ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ici/../lib/commun.sh"
PARAGRAPHE_MOTS="${PARAGRAPHE_MOTS:-}"
PARAGRAPHE_RELANCE="${PARAGRAPHE_RELANCE:-100}"
PARAGRAPHE_ESSAIS="${PARAGRAPHE_ESSAIS:-3}"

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
modele="map-reduce-$langue"

case "$langue" in
  fr) t_constantes="CONSTANTES"; t_extrait="EXTRAIT"; t_question="QUESTION"; t_titre="Extrait"; t_max="PARAGRAPHE_MAX"
      consigne="Extrais maintenant de cet extrait les éléments qui répondent à la question, au format demandé." ;;
  en) t_constantes="CONSTANTS"; t_extrait="EXCERPT"; t_question="QUESTION"; t_titre="Excerpt"; t_max="PARAGRAPH_MAX"
      consigne="Now extract from this excerpt the items that answer the question, in the required format." ;;
  *)  erreur "Langue invalide : $langue (fr ou en)" ;;
esac
verifier_modele "$modele" "$ici/$modele.Modelfile"
etat_materiel
preparer_serie "$travail" "$nom" "$(printf 'mode=map-reduce\nlangue=%s\nquestion=%s' "$langue" "$question")" "$de" "$a"

# Prompt de la tranche : prompt numéro extrait [max]. Les constantes portent
# le nom de la section de l'extrait (EXTRAIT=<n>) et, à une relance, la
# longueur maximale d'un paragraphe (PARAGRAPHE_MAX=<max>).
prompt() {
  local c="$t_extrait=$1"
  if [ -n "${3:-}" ]; then c+=$'\n'"$t_max=$3"; fi
  prompt_complet "$t_constantes" "$c" "$consigne" "$t_extrait" "$2" "$t_question" <(printf '%s\n' "$question")
}
# Texte fixe (hors extrait), constantes comprises.
verifier_tranches "$modele" "$(prompt "$INDEX_BUDGET" /dev/null "$INDEX_BUDGET" | wc -m)" 1

# Longueur, en mots, du plus long paragraphe d'une réponse (lignes
# consécutives hors titres et lignes vides).
plus_long() {
  gawk '/^[ \t]*(#|$)/ { p = 0; next } { p += NF; if (p > m) m = p } END { print m + 0 }'
}

resultats=()
for f in "${TRANCHES[@]}"; do
  res="$SERIE/$(basename "$f")"
  resultats+=("$res")
  if [ -s "$res" ]; then
    echo "Tranche $f déjà faite, on passe" >&2
    continue
  fi
  avant_appel
  echo "Tranche $f -> $res" >&2
  # Relances tant que la réponse est coupée (code 2), ou qu'un paragraphe
  # dépasse PARAGRAPHE_MOTS (s'il est donné) de plus de 10 %. Tout autre échec (contexte dépassé,
  # serveur), ou aucune réponse complète après la dernière relance, arrête le
  # script sans rien écrire : une reprise refera cette tranche.
  max=""
  garde=""
  garde_long=""
  for ((essai = 0; essai <= PARAGRAPHE_ESSAIS; essai++)); do
    if reponse=$(prompt "$(indice_tranche "$f")" "$f" "$max" | appeler_modele "$modele"); then
      long=$(plus_long <<< "$reponse")
      [ "$essai" -eq 0 ] || echo "  Relance $essai ($t_max=$max) : plus long paragraphe $long mots" >&2
      if [ -z "$garde_long" ] || [ "$long" -lt "$garde_long" ]; then garde=$reponse; garde_long=$long; fi
      [ -n "$PARAGRAPHE_MOTS" ] && [ $((long * 10)) -gt $((PARAGRAPHE_MOTS * 11)) ] || break
      [ "$essai" -gt 0 ] || echo "  Plus long paragraphe : $long mots (> $PARAGRAPHE_MOTS)" >&2
    else
      code=$?
      [ "$code" -eq 2 ] || exit 1
      [ "$essai" -eq 0 ] || echo "  Relance $essai ($t_max=$max) : réponse encore coupée" >&2
    fi
    max=$([ -z "$max" ] && echo "${PARAGRAPHE_MOTS:-$PARAGRAPHE_RELANCE}" || echo $((max * 8 / 10)))
  done
  [ -n "$garde_long" ] || erreur "Réponse toujours coupée après $PARAGRAPHE_ESSAIS relances : rien n'est enregistré pour la tranche $f."
  # Écriture puis renommage : un fichier présent est toujours complet.
  echo "$garde" > "$res.tmp"
  mv "$res.tmp" "$res"
done

# Reduce : les réponses à la suite, dans l'ordre des tranches, chacune sous
# un titre « ## Extrait n » ; une réponse vide ou NONE (AUCUN) n'en a pas.
# Chaque tranche étant traitée isolément, deux tranches ne donnent presque
# jamais la même idée : un regroupement par élément (fusion.sh, utile en
# refine) n'aurait rien à réunir. Les titres de niveau 1 ou 2, et une
# parenthèse finale (EXTRAIT: n) ou (NONE) écrits par le modèle, sont retirés.
final="$SERIE/final_$(num "$DE")-$(num "$A").md"
gawk -v titre="$t_titre" '
  function vider() {
    sub(/^\n+/, "", texte); sub(/\n+$/, "", texte)
    if (texte != "" && texte !~ /^(NONE|AUCUN)$/) {
      printf "%s## %s %d\n\n%s\n", (nb++ ? "\n" : ""), titre, n, texte
    }
    texte = ""
  }
  FNR == 1 { if (NR > 1) vider(); n = FILENAME; sub(/^.*\//, "", n); sub(/\.md$/, "", n); n += 0 }
  /^[ \t]*#{1,2}[ \t]/ { next }
  /^### / { elements++ }
  {
    sub(/[ \t]+$/, "")
    # Parenthèse finale écrite par le modèle malgré la consigne (numéro de
    # tranche, que le titre « ## Extrait n » donne, ou NONE) : retirée.
    if (!/^#/) sub(/ *\(((EXTRAIT|EXCERPT): *[0-9]+|NONE|AUCUN)\)$/, "")
    texte = texte $0 "\n"
  }
  END { vider(); printf "%d éléments dans %d extraits\n", elements, nb > "/dev/stderr" }
' "${resultats[@]}" > "$final.tmp"
mv "$final.tmp" "$final"
echo "Résultat final : $final" >&2
