#!/usr/bin/env bash
# Débats des Archives parlementaires (tome XIX) et leur température, par le
# mode refine, sur les séances de septembre 1790 : tranches 1 à 218 (la
# séance du vendredi 1er octobre commence la tranche 219). Le résultat,
# travail-archives/debats-v5/fusion_001-218.md,
# donne pour chaque débat les extraits où il apparaît et sa TEMPERATURE dans
# chacun. Le fusion_001-218.md de l'exemple n'a pas été produit avec cette
# question : voir Archives-parlementaires.md.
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

TEMPERATURE : la température émotionnelle du débat au moment le plus vif de cet EXTRAIT, de 0° à 100°. Appuie-toi sur les indications de séance du compte rendu, entre parenthèses ou en italique (murmures, applaudissements, tumulte, interruptions, rappels à l'ordre, séance suspendue), et sur les paroles adressées à une personne présente :
0° : échanges formels.
10° : discussion calme.
20° : désaccord serein.
30° : opposition marquée.
40° : échanges animés, interruptions.
50° : indignation, protestations, emportements.
60° : mépris ou dénigrement d'un orateur, même formulé avec soin.
70° : injures directes contre un orateur.
80° : accusation grave contre une personne présente.
90° : menace personnelle.
100° : menace de mort.
Repères : de simples murmures : 30° ; un tumulte prolongé : 50° ; traiter les propos d'un orateur de « délire » ou de « folie », ou lui exprimer un « profond mépris » : 60° à 70° ; des menaces contre le président ou un député : 90°.
En 1790, la langue des députés est soutenue : la violence y passe souvent par des phrases longues, polies et bien construites. Juge ce qui est dit à la personne, pas la forme : une attaque élégante reste une attaque.
Les valeurs intermédiaires nuancent l'intensité. Ne confonds pas radicalité politique et tension émotionnelle.
FIN
)

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# Découpage une seule fois, commun aux deux scripts de l'exemple.
[ -e travail-archives/decoupage.txt ] ||
  ./decouper.sh -m premier-dernier-fr -m refine-fr exemples/archives-parlementaires/datalab-convert-archivesparlemen19pariuoft.md travail-archives
refine/refine.sh -a 218 fr travail-archives debats-v5 "$QUESTION"
