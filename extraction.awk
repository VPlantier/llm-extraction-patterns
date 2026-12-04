#!/usr/bin/gawk -f
# Fusion des résultats (refine ou map-reduce), appelée par fusion.sh.
#
# Chaque ligne d'élément a la forme :
#   * **<idée>** <précision> (EXTRAIT: <n>; NOM: valeur; ...)
# La partie entre parenthèses contient les VARIABLES : EXTRAIT (EXCERPT en
# anglais) est le numéro de la tranche où la ligne a été écrite ou mise à
# jour, les autres sont celles que demande la question.
#
# Principe : on suppose que le modèle ne se trompe pas de numéro. Dans un
# fichier NNN.md, seules les lignes dont EXTRAIT vaut NNN sont retenues ; les
# autres sont des lignes recopiées d'une tranche précédente (ou des erreurs) :
# elles sont ignorées. Une ligne sans EXTRAIT compte pour la tranche NNN : en
# map-reduce, le modèle n'écrit pas EXTRAIT, chaque fichier ne venant que de
# sa tranche. Le nom de la variable ajoutée est donné par -v nom_ext=...
# (EXTRAIT par défaut). Un fichier dont le nom n'est pas un numéro (fusion faite
# à la main) est lu en entier, avec EXTRAIT tel qu'il est écrit (« 1-4, 9 »).
#
# Un élément est identifié par son idée générale en gras (**...**), ou, sans
# gras, par tout le texte qui précède la parenthèse. Pour chaque élément, dans
# l'ordre de première apparition :
#   - les précisions différentes, à la suite, séparées par « / » ;
#   - EXTRAIT : les numéros retenus, en plages : 1-3, 5 ;
#   - les autres VARIABLES : les valeurs à la suite, dans l'ordre des
#     fichiers : TEMPERATURE: 10, 10, 20, 50.
# Le titre est le plus fréquent (ou celui donné par -v titre=...).

# Normalisation : espaces simples, pas d'espace aux extrémités.
function norm(s) {
	gsub(/^[ \t]+|[ \t]+$/, "", s)
	gsub(/[ \t]+/, " ", s)
	return s
}

# Ajoute à l'élément k les numéros d'une valeur d'EXTRAIT (« 9 » ou « 1-4, 9 »).
function ajouter_numeros(k, v,    morceaux, bornes, i, j, nm) {
	nm = split(v, morceaux, /[ ,]+/)
	for (i = 1; i <= nm; i++) {
		if (morceaux[i] == "") continue
		if (split(morceaux[i], bornes, "-") == 2)
			for (j = bornes[1] + 0; j <= bornes[2] + 0; j++) numeros[k] = numeros[k] " " j
		else
			numeros[k] = numeros[k] " " (morceaux[i] + 0)
	}
}

# Numéros de l'élément k en plages : « 1-3, 5 ».
function plages(k,    t, n, i, debut, res) {
	n = split(numeros[k], t, " ")
	asort(t, t, "@val_num_asc")
	res = ""
	for (i = 1; i <= n; i++) {
		if (i > 1 && t[i] == t[i - 1]) continue
		debut = t[i]
		while (i < n && t[i + 1] <= t[i] + 1) i++
		res = res (res == "" ? "" : ", ") (t[i] > debut ? debut "-" t[i] : debut)
	}
	return res
}

FNR == 1 {
	# Numéro du fichier : 012.md -> 12 ; vide si le nom n'est pas un numéro.
	f = FILENAME
	sub(/^.*\//, "", f)
	sub(/\.md$/, "", f)
	numero = (f ~ /^[0-9]+$/) ? f + 0 : ""
}

/^[ \t]*#+[ \t]/ {
	t = norm($0)
	ordre[++nbt] = t
	nt[t]++
	next
}

/^[ \t]*[*-][ \t]+[^ \t]/ {
	l = norm($0)
	sub(/^[*-] /, "* ", l)
	# Variables de la parenthèse finale.
	nv = 0
	ext = ""
	if (match(l, / *\([^()]*\)$/)) {
		p = substr(l, RSTART, RLENGTH)
		l = substr(l, 1, RSTART - 1)
		sub(/^ *\(/, "", p)
		sub(/\)$/, "", p)
		nparts = split(p, parts, ";")
		for (i = 1; i <= nparts; i++) {
			if (!(c = index(parts[i], ":"))) continue
			nom = norm(substr(parts[i], 1, c - 1))
			val = norm(substr(parts[i], c + 1))
			if (toupper(nom) ~ /^(EXTRAIT|EXCERPT)$/) {
				ext = val
				nom_ext = nom
			} else {
				noms[++nv] = nom
				vals[nv] = val
			}
		}
	}
	# Dans NNN.md, seules les lignes de la tranche NNN comptent ; une ligne
	# sans EXTRAIT en fait partie.
	if (numero != "" && ext == "") ext = numero
	if (numero != "" && (ext + 0 != numero || ext !~ /^[0-9]+$/)) {
		ignorees++
		next
	}
	# Clé : l'idée générale en gras ; le reste est la précision.
	cle = l
	prec = ""
	if (match(l, /^\* \*\*[^*]+\*\*/)) {
		cle = substr(l, 1, RLENGTH)
		prec = norm(substr(l, RLENGTH + 1))
	}
	if (!(cle in vu)) {
		vu[cle] = ++nb
		elements[nb] = cle
	}
	k = vu[cle]
	if (prec != "" && !((k, prec) in prec_vue)) {
		prec_vue[k, prec] = 1
		precisions[k] = precisions[k] (precisions[k] == "" ? "" : " / ") prec
	}
	if (ext != "") ajouter_numeros(k, ext)
	for (i = 1; i <= nv; i++) {
		if (!((k, noms[i]) in valeurs)) {
			ordre_var[k, ++nbvar[k]] = noms[i]
			valeurs[k, noms[i]] = vals[i]
		} else {
			valeurs[k, noms[i]] = valeurs[k, noms[i]] ", " vals[i]
		}
	}
}

BEGIN { if (nom_ext == "") nom_ext = "EXTRAIT" }

END {
	if (titre == "") {
		for (i = 1; i <= nbt; i++)
			if (nt[ordre[i]] > meilleur) {
				meilleur = nt[ordre[i]]
				titre = ordre[i]
			}
	} else if (titre !~ /^#/) {
		titre = "# " titre
	}
	if (titre != "")
		print titre "\n"
	for (k = 1; k <= nb; k++) {
		p = ""
		if (numeros[k] != "") p = nom_ext ": " plages(k)
		for (j = 1; j <= nbvar[k]; j++) {
			nom = ordre_var[k, j]
			p = p (p == "" ? "" : "; ") nom ": " valeurs[k, nom]
		}
		print elements[k] (precisions[k] == "" ? "" : " " precisions[k]) (p == "" ? "" : " (" p ")")
	}
	printf "%d éléments distincts", nb > "/dev/stderr"
	if (ignorees) printf ", %d lignes ignorées (EXTRAIT différent du numéro du fichier)", ignorees > "/dev/stderr"
	printf "\n" > "/dev/stderr"
}
