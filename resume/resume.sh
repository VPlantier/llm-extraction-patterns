#!/usr/bin/env bash
# Résumé « refine » sans format : les tranches sont lues dans l'ordre, et le
# résumé, en texte libre et en un seul paragraphe, s'allonge à chaque tranche
# selon la demande (par exemple « Résume ce texte dans le style de l'auteur. »).
#
# Le modèle ne recopie jamais rien : il ne fait que résumer un texte en un
# nombre de mots donné (constante MOTS), ce qu'il fait bien, alors qu'il
# recopie tel quel un texte qu'on lui demande de réécrire en plus court.
# Le script fait le reste :
#   - à chaque tranche, le modèle résume la tranche en MOTS mots, avec le
#     résumé précédent comme contexte ; le script ajoute sa réponse à la suite
#     du résumé, séparée par une espace ;
#   - quand le résumé dépasserait RESUME_MOTS mots, un appel préalable le
#     condense (le résumé précédent passé comme extrait) en
#     RESUME_REDUIT × RESUME_MOTS mots. Le modèle réduit souvent trop peu un
#     texte qui ressemble déjà à un résumé : tant que le résultat dépasse la
#     cible de plus de 10 %, la condensation est relancée sur le texte
#     obtenu, avec une cible réduite de 20 %, jusqu'à CONDENSER_ESSAIS
#     essais ; ensuite le script continue avec le plus court obtenu.
#
# Poids : à la tranche n, le résumé précédent couvre n-1 tranches et compte
# n-1 fois plus que la tranche, qui en fait donc 1/n. La tranche est résumée
# en (mots du résumé précédent) / (n-1) mots, au moins MOTS_TRANCHE_MIN. La
# première tranche est résumée en RESUME_TRANCHE mots.
#
# Le résumé après la tranche N est dans travail/<série>/N.md ; le dernier est
# le résumé de tout l'intervalle. Le résumé de départ est le fichier qui
# précède la première tranche traitée (000.md, ou 011.md avec -d 12) : s'il
# existe, il est utilisé tel quel ; sinon il est créé vide.
#
# Variables d'environnement :
#   RESUME_MOTS       longueur maximale du résumé, en mots (défaut 600)
#   RESUME_REDUIT     part de RESUME_MOTS après condensation (défaut 0.7)
#   RESUME_TRANCHE    longueur du résumé de la première tranche (défaut 150)
#   MOTS_TRANCHE_MIN  longueur minimale du résumé d'une tranche (défaut 20)
#   CONDENSER_ESSAIS  nombre maximal d'essais d'une condensation (défaut 3)
set -euo pipefail
ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ici/../lib/commun.sh"

usage() {
  cat >&2 <<EOF
Usage : $0 [-d de] [-a à] fr|en dossier_de_travail série "demande"
  -d, -a  numéros de la première et de la dernière tranche (défaut : toutes)
Exemple de demande : "Résume ce texte dans le style de l'auteur."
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
demande="$4"
modele="resume-$langue"
RESUME_MOTS="${RESUME_MOTS:-600}"
RESUME_REDUIT="${RESUME_REDUIT:-0.7}"
RESUME_TRANCHE="${RESUME_TRANCHE:-150}"
MOTS_TRANCHE_MIN="${MOTS_TRANCHE_MIN:-20}"
CONDENSER_ESSAIS="${CONDENSER_ESSAIS:-3}"

case "$langue" in
  fr) t_constantes="CONSTANTES"; t_extrait="EXTRAIT"; t_mots="MOTS"
      t_resume="RÉSUMÉ PRÉCÉDENT"; t_demande="DEMANDE"; rien="RIEN"
      vide="(aucun résumé pour l'instant)"
      consigne="Résume maintenant l'extrait, selon la demande, en environ MOTS mots." ;;
  en) t_constantes="CONSTANTS"; t_extrait="EXCERPT"; t_mots="WORDS"
      t_resume="PREVIOUS SUMMARY"; t_demande="REQUEST"; rien="NOTHING"
      vide="(no summary yet)"
      consigne="Now summarise the excerpt, following the request, in about WORDS words." ;;
  *)  erreur "Langue invalide : $langue (fr ou en)" ;;
esac
verifier_modele "$modele" "$ici/$modele.Modelfile"
etat_materiel
preparer_serie "$travail" "$nom" "$(printf 'mode=resume\nlangue=%s\ndemande=%s' "$langue" "$demande")" "$de" "$a"

# Prompt : prompt numéro fichier_extrait fichier_résumé mots.
prompt() {
  prompt_complet "$t_constantes" "$t_extrait=$1"$'\n'"$t_mots=$4" "$consigne" \
    "$t_extrait" "$2" "$t_resume" "$3" "$t_demande" <(printf '%s\n' "$demande")
}
# Texte fixe (hors extrait et résumé, constantes comprises). Le résumé relu
# compte comme une réponse : k = 2.
verifier_tranches "$modele" "$(prompt "$INDEX_BUDGET" /dev/null /dev/null "$INDEX_BUDGET" | wc -m)" 2
num_predict=$(parametre_modele "$modele" num_predict)
# Le résumé relu (et, lors d'une condensation, passé comme extrait) doit
# tenir dans num_predict tokens : environ 7 caractères par mot en français,
# espace et ponctuation compris.
awk -v m="$RESUME_MOTS" -v r="$CAR_PAR_TOKEN" -v np="$num_predict" 'BEGIN {
  if (m * 7 / r > np) exit 1 }' ||
  erreur "RESUME_MOTS=$RESUME_MOTS est trop grand pour num_predict $num_predict : le résumé relu ne tiendrait pas dans le budget de contexte."

# Un seul paragraphe : fins de ligne remplacées par une espace, espaces
# multiples réduits à une.
un_paragraphe() { tr '\n' ' ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//'; }

# Résumé d'un texte par le modèle, en un paragraphe.
# Usage : resumer numéro fichier_extrait fichier_résumé mots
# À appeler dans une affectation : un échec de l'appel arrête le script.
resumer() {
  local r
  r=$(prompt "$@" | appeler_modele "$modele") || exit 1
  un_paragraphe <<< "$r"
}

depart="$SERIE/$(num $((DE - 1))).md"
if [ -s "$depart" ]; then
  echo "Résumé de départ : $depart (existant, utilisé tel quel)" >&2
else
  echo "$vide" > "$depart"
  echo "Résumé de départ : $depart (vide)" >&2
fi
cible=$(awk -v m="$RESUME_MOTS" -v r="$RESUME_REDUIT" 'BEGIN { print int(m * r) }')
vide_f="$SERIE/.vide"
echo "$vide" > "$vide_f"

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

  # Résumé précédent, copié à part : il peut être condensé.
  courant="$suiv.prec"
  if [ "$(cat "$prec")" = "$vide" ] || [ "$i" -eq 1 ]; then
    cp "$vide_f" "$courant"
    w=0
    mots=$RESUME_TRANCHE
  else
    cp "$prec" "$courant"
    w=$(wc -w < "$courant")
    mots=$((w / (i - 1)))
    [ "$mots" -ge "$MOTS_TRANCHE_MIN" ] || mots=$MOTS_TRANCHE_MIN
    if [ $((w + mots)) -gt "$RESUME_MOTS" ]; then
      # Condensation : le résumé précédent est résumé comme un extrait,
      # sans résumé précédent ; relancée tant qu'elle dépasse la cible de
      # plus de 10 %, sur le texte obtenu, avec une cible réduite.
      visee=$cible
      for ((essai = 1; essai <= CONDENSER_ESSAIS; essai++)); do
        condense=$(resumer "$((i - 1))" "$courant" "$vide_f" "$visee")
        n=$(wc -w <<< "$condense")
        echo "  Condensation $essai : $(wc -w < "$courant") mots -> $n (visé $visee)" >&2
        # On garde le plus court.
        if [ "$n" -lt "$(wc -w < "$courant")" ]; then echo "$condense" > "$courant"; fi
        [ $((n * 10)) -gt $((cible * 11)) ] || break
        visee=$((visee * 8 / 10))
      done
      w=$(wc -w < "$courant")
      mots=$((w / (i - 1)))
      [ "$mots" -ge "$MOTS_TRANCHE_MIN" ] || mots=$MOTS_TRANCHE_MIN
    fi
  fi

  # En cas d'échec d'un appel (réponse coupée, contexte dépassé), le script
  # s'arrête sans rien écrire : une reprise refera cette tranche.
  ajout=$(resumer "$i" "$f" "$courant" "$mots")
  if [ "$ajout" = "$rien" ]; then
    echo "  Tranche sans apport : résumé inchangé" >&2
    ajout=""
  else
    echo "  $t_mots=$mots : $(echo "$ajout" | wc -w) mots" >&2
  fi
  if [ "$w" -eq 0 ]; then
    nouveau="$ajout"
  else
    nouveau=$(printf '%s %s' "$(cat "$courant")" "$ajout" | un_paragraphe)
  fi
  rm -f "$courant"
  [ -n "$nouveau" ] || nouveau="$vide"
  echo "  Résumé : $(echo "$nouveau" | wc -w) mots" >&2

  # Écriture puis renommage : un fichier présent est toujours complet.
  echo "$nouveau" > "$suiv.tmp"
  mv "$suiv.tmp" "$suiv"
done
rm -f "$vide_f"
echo "Résumé final : $SERIE/$(num "$A").md" >&2
