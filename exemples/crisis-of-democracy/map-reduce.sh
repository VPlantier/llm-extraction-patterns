#!/usr/bin/env bash
# Main proposals of « The Crisis of Democracy » (Crozier, Huntington,
# Watanuki, report to the Trilateral Commission, 1975), converted to Markdown,
# by the map-reduce mode, in English. The result,
# travail-crisis/propositions6/final_<de>-<à>.md (copied here), gives the
# proposals under the title of the EXCERPT where each one appears.
set -euo pipefail

QUESTION=$(cat <<'FIN'
Identify the main PROPOSALS of the authors: the measures, reforms or remedies they recommend, and their prescriptions, even when stated as a need or a condition (« X is needed », « democracy requires … »). Leave out pure diagnoses, descriptions and findings, and the proposals of others that the authors only report or criticize.
Then for each one of these PROPOSALS, write:
- <The Main idea>: the object of the proposal, for example « Expansion of higher education ».
- <The paragraph>: use an assertive style. First state the proposal then argue it with the arguments used in the text and specify HOW they should be done. 
FIN
)

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# Découpage une seule fois ; relancer le script reprend là où il s'était arrêté.
[ -e travail-crisis/decoupage.txt ] ||
  ./decouper.sh -m map-reduce-en exemples/crisis-of-democracy/datalab-convert-crisis_of_democracy_text.md travail-crisis
map-reduce/map-reduce.sh en travail-crisis proposition7 "$QUESTION"
