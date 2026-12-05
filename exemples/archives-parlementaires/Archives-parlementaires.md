# Test des modes premier-dernier et refine : Archives parlementaires, tome XIX

## Le document

*Archives parlementaires de 1787 à 1860*, première série, tome XIX : les comptes
rendus des séances de l'Assemblée nationale du 16 septembre au 23 octobre 1790,
suivis d'annexes, d'une table des matières et d'une table des orateurs.

Le volume vient d'archive.org (identifiant `archivesparlemen19pariuoft`,
<https://archive.org/details/archivesparlemen19pariuoft>). Il a été converti en
Markdown avec datalab (environ 5,3 millions de caractères). Le fichier converti
n'est pas versionné : pour refaire le test, le placer ici sous le nom
`datalab-convert-archivesparlemen19pariuoft.md`.

Les deux scripts partagent le même découpage : 526 tranches de 10 700 caractères au
plus, dans `travail-archives/`.

## premier-dernier.sh : première et dernière séance

Le critère (variable `CRITERE` en tête du script) demande la date complète d'une
séance, dans l'en-tête qui ouvre son compte rendu. Il ne demande pas le numéro de
l'extrait : `premier-dernier.sh` l'ajoute lui-même au résultat.

Résultat (`final_001-526.md`) :

```
* **jeudi 16 septembre 1790** (EXTRAIT: 1)
* **samedi 23 octobre 1790** Séance du samedi 23 octobre 1790, au matin (1). (EXTRAIT: 502)
```

Ce sont bien la première et la dernière séance du volume. Seules 26 tranches sur
526 ont été analysées (la première, puis les dernières en remontant jusqu'à la
502) : 2 minutes.

Le critère doit écarter la table des matières de fin de volume, pleine de mentions
« SÉANCE DU SOIR » sans date. Un premier critère, moins précis, renvoyait comme
dernière séance « SÉANCE DU SOIR », dans la table des matières (extrait 510).

## refine.sh : débats et température

La question (variable `QUESTION` en tête du script) demande les débats et, pour
chacun, sa TEMPERATURE émotionnelle de 0° à 100°. La fusion donne pour chaque
débat les extraits où il apparaît et sa TEMPERATURE dans chacun.

Le script a porté sur les séances de septembre 1790 : tranches 1 à 218 (la séance
du vendredi 1er octobre commence la tranche 219), environ 2 heures. Résultat
(`fusion_001-218.md`) : 83 débats, par exemple :

```
* **Pouvoirs des députés liégeois** tumulte et opposition sur la légitimité des pouvoirs (EXTRAIT: 44; TEMPERATURE: 50°)
* **Exécution des décrets de l'Assemblée** débat sur l'obéissance aux décrets et la motion de rappel à l'ordre (EXTRAIT: 45; TEMPERATURE: 40°)
* **Projet de décret Duval** débat sur le contenu et les conséquences du projet de décret (EXTRAIT: 212; TEMPERATURE: 60°)
```

Il reste des doublons sous des idées en gras différentes (« Traitement des ordres
religieux » / « Traitement des religieux ») et quelques lignes qui ne sont pas des
débats (« Vœux des manufactures de Louviers »).

### Températures corrigées à la main

Le résultat a été produit avec une question précédente, où la TEMPERATURE était
celle de « cet EXTRAIT, d'après les seules manifestations observables dans les
échanges ». Le modèle la sous-estimait : à l'extrait 214 (menaces au président,
huissiers, président qui se couvre), il donnait 50°.

La question du script est la version corrigée. Elle demande le moment le plus vif
de l'EXTRAIT, s'appuie sur les indications de séance (entre parenthèses ou en
italique) et donne des repères. Elle précise aussi que la langue des députés de
1790 est soutenue : le modèle jugeait tiède une attaque formulée en phrases longues
et polies (« délire », « folie », « profond mépris » à l'extrait 212).

Pour ne pas refaire les 218 tranches, la question corrigée n'a été testée que sur
les passages les plus chauds et la tranche qui suit chacun (44 à 46, 212 à 215),
en repartant des notes de la première série. Ses TEMPERATURE ont ensuite été
reportées à la main dans `fusion_001-218.md` :

| Extrait | Première question | Question corrigée |
|---|---|---|
| 44 | 40° | 50° |
| 212 | 50° | 60° |
| 213 | 40° | 30° |
| 214 | 50° | 90° |

Les extraits 45 et 215 gardent la même TEMPERATURE. À l'extrait 46 (un discours
sur Liège, sans opposition), la question corrigée n'ajoute pas de débat ; la ligne
« Créance du pays de Liège » a été laissée.

Les autres extraits n'ont pas été refaits : leurs TEMPERATURE restent celles de la
première question, et sont probablement encore sous-estimées. Le script, lui,
produit le résultat de la question corrigée dans une nouvelle série
(`travail-archives/debats-v5/`).
