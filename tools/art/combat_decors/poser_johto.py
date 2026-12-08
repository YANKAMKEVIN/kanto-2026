#!/usr/bin/env python3
"""Pose les décors de combat peints de Johto (demande de Kevin du 2026-12-08).

Sources : `tools/art/combat_decors/sources_johto/<prompt>.jpg` (Runway, Nano Banana Pro, 21:9 en 2K ;
prompts dans `prompts/johto/`, tâches dans `prompts/johto/taches_runway.txt`). Chaque source est
recadrée au rapport 2340 × 1080 (centre, ou décalage `dx` en fraction), réduite à 2340 × 1080, puis
écrite en `assets/battle/decors/<id>_back.webp`. Le script tient aussi à jour `data/battle/decors.json`
(entrée du décor et cartes qui l'utilisent).

  python3 tools/art/combat_decors/poser_johto.py            # tout
  python3 tools/art/combat_decors/poser_johto.py --planche build/planche.png
"""
import json
import os
import re
import sys
from collections import OrderedDict

from PIL import Image

RACINE = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SOURCES = os.path.join(os.path.dirname(__file__), "sources_johto")
SORTIE = os.path.join(RACINE, "assets", "battle", "decors")
DONNEES = os.path.join(RACINE, "data", "battle", "decors.json")
TAILLE = (2340, 1080)
PLAYER_FEET = [716, 972]

# id du décor : (prompt source, zone, variante, pieds de l'adversaire [x, y] en px du master,
#                horizon en px, décalage horizontal du recadrage en fraction, cartes)
DECORS = OrderedDict([
	("route_36_chemin", ("johto_route_chemin", "route_36", "chemin", [1559, 560], 346, 0.0,
		["route_34", "route_35", "route_36", "route_37"])),
	("route_39_paturage", ("johto_ferme_paturages", "route_39", "paturage", [1559, 560], 324, 0.0,
		["route_38", "route_39"])),
	("ecruteak_erables", ("johto_ecruteak_erables", "ecruteak_city", "erables", [1559, 572], 356, 0.0,
		["ecruteak_city", "bell_tower_woods"])),
	("ruins_of_alph_plateau", ("johto_ruines_alpha", "ruins_of_alph", "plateau", [1559, 560], 346, 0.0,
		["ruins_of_alph"])),
	("goldenrod_place", ("johto_doublonville_place", "goldenrod_city", "place", [1559, 560], 367, 0.0,
		["goldenrod_city"])),
	("ilex_forest_sous_bois", ("johto_bois_chenes", "ilex_forest", "sous_bois", [1559, 583], 389, 0.0,
		["ilex_forest"])),
	("lake_of_rage_rive", ("johto_lac_colere", "lake_of_rage", "rive", [1559, 594], 335, 0.0,
		["lake_of_rage", "route_43"])),
	("route_42_montagne", ("johto_montagne", "route_42", "montagne", [1559, 560], 324, 0.0,
		["route_42", "blackthorn_city", "route_28", "silver_trail"])),
	("mt_silver_neige", ("johto_mont_argent", "mt_silver_outside", "neige", [1559, 560], 324, 0.0,
		["mt_silver_outside", "mt_silver_summit"])),
	("radio_tower_studio", ("johto_tour_radio", "goldenrod_radio_tower_2f", "studio", [1559, 583], 389, 0.0,
		["goldenrod_radio_tower_1f", "goldenrod_radio_tower_2f", "goldenrod_radio_tower_3f",
			"goldenrod_radio_tower_4f", "goldenrod_radio_tower_5f"])),
])


def recadrer(img: Image.Image, dx: float) -> Image.Image:
	w, h = img.size
	cible = TAILLE[0] / TAILLE[1]
	if w / h > cible:
		nw = round(h * cible)
		x0 = round((w - nw) / 2 + dx * w)
		x0 = max(0, min(w - nw, x0))
		img = img.crop((x0, 0, x0 + nw, h))
	else:
		nh = round(w / cible)
		y0 = (h - nh) // 2
		img = img.crop((0, y0, w, y0 + nh))
	return img.resize(TAILLE, Image.LANCZOS)


def poser_images() -> list:
	poses = []
	for ident, (src, *_reste) in DECORS.items():
		dx = _reste[4]
		chemin = os.path.join(SOURCES, src + ".jpg")
		if not os.path.exists(chemin):
			print("absent :", chemin)
			continue
		img = recadrer(Image.open(chemin).convert("RGB"), dx)
		img.save(os.path.join(SORTIE, ident + "_back.webp"), "WEBP", quality=92, method=6)
		poses.append(ident)
	return poses


def mettre_a_jour_donnees(poses: list) -> None:
	"""Édite decors.json en texte pour garder sa mise en forme compacte écrite à la main."""
	with open(DONNEES, encoding="utf-8") as f:
		texte = f.read()
	for ident in poses:
		_src, zone, variante, foe, horizon, _dx, cartes = DECORS[ident]
		bloc = (
			'\t\t"%s": {\n'
			'\t\t\t"zone": "%s", "variant": "%s",\n'
			'\t\t\t"back": "res://assets/battle/decors/%s_back.webp",\n'
			'\t\t\t"size": [%d, %d], "foe_feet": [%d, %d], "player_feet": [%d, %d], "horizon": %d\n'
			'\t\t},\n'
		) % (ident, zone, variante, ident, TAILLE[0], TAILLE[1], foe[0], foe[1],
			PLAYER_FEET[0], PLAYER_FEET[1], horizon)
		existant = re.search(r'\t\t"%s": \{\n.*?\n\t\t\},\n' % re.escape(ident), texte, re.S)
		if existant:
			texte = texte[:existant.start()] + bloc + texte[existant.end():]
		else:
			ancre = '\t"decors": {\n'
			i = texte.index(ancre) + len(ancre)
			texte = texte[:i] + bloc + texte[i:]
		for carte in cartes:
			motif = re.compile(r'(\t\t"%s": )\[[^\]]*\]' % re.escape(carte))
			remplacement = r'\g<1>[{ "decor": "%s" }]' % ident
			texte, n = motif.subn(remplacement, texte)
			if n != 1:
				raise SystemExit("carte %s : %d entrée(s) dans places" % (carte, n))
	json.loads(texte)
	with open(DONNEES, "w", encoding="utf-8") as f:
		f.write(texte)


def planche(chemin: str) -> None:
	vignettes = []
	for ident in DECORS:
		p = os.path.join(SORTIE, ident + "_back.webp")
		if os.path.exists(p):
			vignettes.append(Image.open(p).convert("RGB").resize((780, 360), Image.LANCZOS))
	if not vignettes:
		return
	cols = 2
	rangs = (len(vignettes) + cols - 1) // cols
	out = Image.new("RGB", (cols * 790 + 10, rangs * 370 + 10), (24, 26, 32))
	for i, v in enumerate(vignettes):
		out.paste(v, (10 + (i % cols) * 790, 10 + (i // cols) * 370))
	out.save(chemin)


if __name__ == "__main__":
	if "--planche" in sys.argv:
		planche(sys.argv[sys.argv.index("--planche") + 1])
		sys.exit(0)
	faits = poser_images()
	mettre_a_jour_donnees(faits)
	print("posés :", faits)
