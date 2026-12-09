#!/usr/bin/env python3
"""Retouches des sources Runway de Johto. Efface les repères « A » / « B » que Runway a recopiés des images de référence dans quatre
décors de Johto (positions des Pokémon). Chaque lettre est recouverte d'un morceau de sol voisin,
choisi propre, au ton accordé à son entourage, fondu sur les bords. Lit `sources_johto/originaux/<nom>.jpg` (sortie Runway telle
quelle) et écrit `sources_johto/<nom>.jpg`.

  python3 tools/art/combat_decors/retouche_lettres_johto.py
puis `poser_johto.py`.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ICI = os.path.join(os.path.dirname(__file__), "sources_johto")
# Boîtes des lettres dans la source 3168 × 1344 (x0, y0, x1, y1), contour compris.
LETTRES = {
	"johto_route_chemin": [(2088, 875, 2165, 974), (913, 1192, 978, 1284)],
	"johto_ruines_alpha": [(838, 932, 922, 1017), (2123, 750, 2197, 834)],
	"johto_bois_chenes": [(2174, 841, 2272, 944), (856, 1056, 944, 1154)],
	"johto_mont_argent": [(876, 912, 937, 988), (2214, 728, 2278, 802)],
}
## Raccord entre les deux moitiés générées séparément (colonne de la couture, en pixels source) : le
## ciel de droite sortait plus bleu. Écart mesuré rangée par rangée, lissé, réparti à moitié de part
## et d'autre et effacé en douceur sur RACCORD_PORTEE pixels.
RACCORDS = {"johto_ruines_alpha": 1584}
RACCORD_PORTEE = 900
MARGE = 14
FONDU = 4
ELARGI = 13
## Écart (somme RVB) au ton du sol voisin au-delà duquel un pixel appartient à la lettre.
SEUIL = 120
ITERATIONS = 1500


def _effacer(a: np.ndarray, boite: tuple) -> None:
	x0, y0, x1, y1 = boite
	x0 -= MARGE; y0 -= MARGE; x1 += MARGE; y1 += MARGE
	w, h = x1 - x0, y1 - y0
	anneau = np.concatenate([a[y0 - 8:y0, x0:x1].reshape(-1, 3), a[y1:y1 + 8, x0:x1].reshape(-1, 3),
		a[y0:y1, x0 - 8:x0].reshape(-1, 3), a[y0:y1, x1:x1 + 8].reshape(-1, 3)])
	cible = anneau.mean(0)
	meilleur = None
	for dx in (-(w + 20), w + 20, -(2 * w + 40), 2 * w + 40):
		for dy in (0, -h // 2, h // 2):
			sx0, sy0 = x0 + dx, y0 + dy
			if sx0 < 0 or sy0 < 0 or sx0 + w > a.shape[1] or sy0 + h > a.shape[0]:
				continue
			morceau = a[sy0:sy0 + h, sx0:sx0 + w]
			lum = morceau.mean(2)
			sale = ((lum < 30) | (lum > 245)).mean()
			ecart = abs(morceau.reshape(-1, 3).mean(0) - cible).sum() + 400 * sale
			if meilleur is None or ecart < meilleur[0]:
				meilleur = (ecart, morceau.copy())
	morceau = meilleur[1]
	# Masque : pixels de la lettre et de son contour (écart franc au sol qui l'entoure), élargis.
	zone = a[y0:y1, x0:x1].copy()
	ecart = np.abs(zone - cible).sum(2)
	rouge = (zone[..., 0] > 170) & (zone[..., 1] < 90)
	lettre = Image.fromarray(((ecart > SEUIL) | rouge).astype(np.uint8) * 255)
	dur = np.asarray(lettre.filter(ImageFilter.MaxFilter(ELARGI))) > 0
	# Remplissage harmonique (le ton glisse d'un bord à l'autre, sans pavé), puis grain du sol
	# voisin (détail haute fréquence du morceau propre) pour ne pas laisser de tache lisse.
	u = zone.copy()
	u[dur] = cible
	for _ in range(ITERATIONS):
		moy = (np.roll(u, 1, 0) + np.roll(u, -1, 0) + np.roll(u, 1, 1) + np.roll(u, -1, 1)) / 4
		u[dur] = moy[dur]
	flou = np.asarray(Image.fromarray(morceau.astype(np.uint8)).filter(ImageFilter.GaussianBlur(6))).astype(float)
	u[dur] += (morceau - flou)[dur]
	doux = np.asarray(Image.fromarray(dur.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(FONDU)))
	m = (np.maximum(doux.astype(float) / 255, dur))[..., None]
	a[y0:y1, x0:x1] = np.clip(zone * (1 - m) + u * m, 0, 255)

def _raccorder(a: np.ndarray, x: int) -> None:
	gauche = a[:, x - 10:x - 1].mean(1)
	droite = a[:, x:x + 9].mean(1)
	ecart = Image.fromarray(np.clip((gauche - droite) / 2 + 128, 0, 255).astype(np.uint8)[:, None, :]
		.repeat(4, 1)).filter(ImageFilter.GaussianBlur(25))
	d = (np.asarray(ecart).astype(float)[:, 0, :] - 128)[:, None, :]
	cols = np.arange(a.shape[1])
	poids_droite = np.clip(1 - (cols - x) / RACCORD_PORTEE, 0, 1) * (cols >= x)
	poids_gauche = np.clip(1 - (x - 1 - cols) / RACCORD_PORTEE, 0, 1) * (cols < x)
	a += d * poids_droite[None, :, None] - d * poids_gauche[None, :, None]


def main() -> None:
	for nom, boites in LETTRES.items():
		chemin = os.path.join(ICI, nom + ".jpg")
		original = os.path.join(ICI, "originaux", nom + ".jpg")
		a = np.asarray(Image.open(original).convert("RGB")).astype(float)
		if nom in RACCORDS:
			_raccorder(a, RACCORDS[nom])
		for boite in boites:
			_effacer(a, boite)
		Image.fromarray(a.round().astype(np.uint8)).save(chemin, quality=95)
		print("retouché :", nom)


if __name__ == "__main__":
	main()
