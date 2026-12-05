#!/usr/bin/env bash
# Débats des Archives parlementaires (tome XIX) et leur température, par le
# mode refine, sur les séances de septembre 1790 : tranches 1 à 218 (la
# séance du vendredi 1er octobre commence la tranche 219). Le résultat,
# travail-archives/debats/fusion_001-218.md,
# donne pour chaque débat les extraits où il apparaît et sa TEMPERATURE dans
# chacun.
set -euo pipefail

QUESTION=$(cat <<'FIN'
**1. DÉBATS**

- Un débat oppose au moins deux orateurs qui défendent des positions différentes sur un même objet. Une réclamation, une pétition, une lecture de lettre, un rapport ou un décret adopté sans opposition n'en est pas un.
- Nomme chaque débat par son objet, en 6 mots au plus, sans « et » ni énumération, et non par le type d'acte : « Rachat des droits féodaux », pas « Projet de décret » ni « Rapport relatif au… ».
- Ajoute au plus un nouveau débat par EXTRAIT, même si l'EXTRAIT en contient plusieurs : retiens le débat principal ; en cas d'hésitation, celui dont la TEMPERATURE est la plus élevée.
- Avant d'ajouter un débat, cherche dans les NOTES ACTUELLES un débat sur le même objet, même formulé autrement : s'il existe, garde sa ligne et son idée générale en gras mot pour mot, mets seulement à jour ses VARIABLES, et ne crée pas de nouvelle ligne.
- Si la discussion passe à un autre objet, c'est un nouveau débat.
- Si l'EXTRAIT ne contient aucun dialogue, renvoie les NOTES ACTUELLES sans les modifier.

**2. VARIABLE TEMPERATURE**

TEMPERATURE : la température émotionnelle du débat dans cet EXTRAIT, de 0° à 100°, d'après les seules manifestations observables dans les échanges :
0° : échanges formels.
10° : discussion calme.
20° : désaccord serein.
30° : opposition marquée.
40° : échanges animés, interruptions.
50° : indignation, protestations, emportements.
60° : atteintes personnelles injurieuses.
70° : insultes et attaques personnelles.
80° : accusation grave contre une personne présente.
90° : menace personnelle.
100° : menace de mort.
Les valeurs intermédiaires nuancent l'intensité. Ne confonds pas radicalité politique et tension émotionnelle.
FIN
)

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# Découpage une seule fois, commun aux deux scripts de l'exemple.
[ -e travail-archives/decoupage.txt ] ||
  ./decouper.sh -m premier-dernier-fr -m refine-fr exemples/archives-parlementaires/datalab-convert-archivesparlemen19pariuoft.md travail-archives
refine/refine.sh -a 218 fr travail-archives debats "$QUESTION"
