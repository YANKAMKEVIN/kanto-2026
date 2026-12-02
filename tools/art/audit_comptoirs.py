#!/usr/bin/env python3
"""Recensement des comptoirs peints dans le fond des intérieurs (retour de Kevin du 2026-12-02).

Un PNJ juste au-dessus d'une case bloquée d'un intérieur peut se tenir derrière un comptoir
peint dans le fond (`Shell`) : sans devant (data/world/painted_fronts.json, PaintedFronts), il
semble debout sur le plateau. Pour chaque candidat, le script mesure le bord du meuble peint
dans la colonne du PNJ et écrit une vignette (case du PNJ en cyan, ses pieds en rouge) dans
build/captures/audit_comptoirs/ pour relecture. Il signale les candidats sans devant déclaré
dont le meuble entre de plus de 12 px dans la case du PNJ.

Usage : python3 tools/art/audit_comptoirs.py
"""
import glob
import json
import os
import re

from PIL import Image, ImageDraw

T = 96
OUT = "build/captures/audit_comptoirs"
SEUIL = 12
# Candidats relus et écartés (2026-12-02) : pas de meuble qui passe devant le PNJ.
ECARTES = {
    ("celadon_restaurant", "diner"): "lambris du mur, pas un comptoir",
    ("cinnabar_lab_fossil", "seel_scientist"): "bord du mur",
    ("ss_anne_lower_deck", "ss_anne_lower_deck_tm08"): "objet au sol, lames du parquet",
    ("ss_anne_main_deck", "marin_passerelle"): "poteau de rambarde, 11 px seulement",
}


def blocked_cells(s):
    m = re.search(r"blocked_cells = Array\[Vector2i\]\(\[(.*?)\]\)", s)
    if not m:
        return set()
    return {(int(a), int(b)) for a, b in re.findall(r"Vector2i\((\d+), (\d+)\)", m.group(1))}


def shell_texture(s):
    sh = re.search(r'\[node name="Shell".*?\n((?:[^\[\n].*\n)*)', s)
    if not sh or "position = " in sh.group(1):
        return None
    tid = re.search(r'texture = ExtResource\("([^"]+)"\)', sh.group(1))
    if not tid:
        return None
    p = re.search(r'path="res://([^"]+)" id="%s"' % re.escape(tid.group(1)), s)
    return p.group(1) if p else None


def edge(px, cx, row):
    """Ordonnée du plus fort saut de luminance autour du haut de la rangée du meuble."""
    prev, best = None, (0, None)
    for yy in range(row * T - 110, row * T + 30):
        v = sum(px[cx + dx, yy] for dx in range(-30, 31, 5)) / 13
        if prev is not None and abs(v - prev) > best[0]:
            best = (abs(v - prev), yy)
        prev = v
    return best[1]


def main():
    fronts = json.load(open("data/world/painted_fronts.json"))["maps"]
    os.makedirs(OUT, exist_ok=True)
    manquants = 0
    for tscn in sorted(glob.glob("game/world/maps/*.tscn")):
        s = open(tscn).read()
        mid = re.search(r'map_id = &"([^"]+)"', s)
        tex = shell_texture(s)
        if "interior = true" not in s or not mid or not tex:
            continue
        mid = mid.group(1)
        npcf = f"data/npcs/{mid}.json"
        if not os.path.exists(npcf):
            continue
        blocked = blocked_cells(s)
        im = Image.open(tex).convert("RGB")
        lum = im.convert("L").load()
        for nid, n in json.load(open(npcf)).items():
            if nid.startswith("_") or "cell" not in n:
                continue
            x, y = n["cell"]
            if (x, y + 1) not in blocked:
                continue
            e = edge(lum, x * T + 48, y + 1)
            entre = (y + 1) * T - e if e is not None else 0
            couvert = any(f["row"] == y + 1 and f["rect"][0] < (x + 1) * T and x * T < f["rect"][0] + f["rect"][2]
                          for f in fronts.get(mid, []))
            if couvert:
                etat = "devant"
            elif (mid, nid) in ECARTES:
                etat = "écarté (%s)" % ECARTES[(mid, nid)]
            else:
                etat = "A TRAITER" if entre > SEUIL else "ok"
            if etat == "A TRAITER":
                manquants += 1
            print(f"{mid:32} {nid:24} ({x}, {y}) meuble +{entre:3d} px  {etat}")
            box = (max(0, (x - 2) * T), max(0, (y - 1) * T),
                   min(im.width, (x + 3) * T), min(im.height, (y + 2) * T + 48))
            c = im.crop(box)
            d = ImageDraw.Draw(c)
            yb = (y + 1) * T - box[1]
            d.line([(0, yb), (c.width, yb)], fill=(255, 0, 0), width=2)
            xl = x * T - box[0]
            d.rectangle([xl, yb - T, xl + T, yb], outline=(0, 255, 255), width=2)
            c.save(f"{OUT}/{mid}_{nid}.png")
    print(f"{manquants} comptoir(s) à traiter")
    return 1 if manquants else 0


if __name__ == "__main__":
    raise SystemExit(main())
