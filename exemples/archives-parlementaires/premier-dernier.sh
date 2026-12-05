#!/usr/bin/env bash
# Première et dernière séance des Archives parlementaires (tome XIX),
# converties en Markdown. Le résultat, travail-archives/dates/final_<de>-<à>.md,
# donne pour chaque date l'extrait (la tranche) où elle a été trouvée, sans que
# le critère le demande : premier-dernier.sh l'ajoute lui-même.
set -euo pipefail

CRITERE="la date complète d'une séance de l'Assemblée nationale (jour de la semaine, jour, mois et année, par exemple « samedi 18 septembre 1790 »), dans l'en-tête qui ouvre le compte rendu de la séance (« Séance du … »). Ne retiens ni une mention de séance sans date (« SÉANCE DU SOIR »), ni une date citée dans le texte, ni une ligne de table des matières."

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# Découpage une seule fois, commun aux deux scripts de l'exemple.
[ -e travail-archives/decoupage.txt ] ||
  ./decouper.sh -m premier-dernier-fr -m refine-fr exemples/archives-parlementaires/datalab-convert-archivesparlemen19pariuoft.md travail-archives
premier-dernier/premier-dernier.sh fr travail-archives dates "$CRITERE"
