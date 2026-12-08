"""Pose l'illustration peinte de Johto et ses rectangles de zones.

Source : tools/art/carte_johto/candidats/<version>.png (2752 x 1536, peinte d'après
guide_disposition.png et le style de kanto_placeholder.webp). Sortie : l'image ramenée à 992 px de
haut (rapport gardé) en WebP qualité 90, et assets/ui/map/johto_placeholder_areas.json.
Les rectangles sont relevés à l'œil sur l'image, en coordonnées d'une largeur de 1586 px, puis
étirés en largeur. Usage : python3 tools/art/carte_johto/poser_carte.py [v2] [--apercu chemin.png]
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
H = 992
# [x, y, l, h] relevés sur l'image affichée en 1586 x 992.
AREAS_1586 = {
    "cianwood_city": [35, 375, 190, 150],
    "tide_cave": [40, 325, 180, 48],
    "goeland_deck": [130, 480, 80, 75],
    "route_40": [205, 560, 85, 100],
    "route_41": [80, 680, 190, 110],
    "whirl_islands": [65, 795, 190, 150],
    "olivine_city": [295, 450, 170, 215],
    "sea_cave": [520, 690, 120, 75],
    "route_39": [470, 520, 135, 70],
    "route_38": [545, 325, 90, 85],
    "ecruteak_city": [505, 190, 190, 130],
    "burned_tower": [625, 100, 75, 120],
    "bell_tower": [512, 95, 70, 120],
    "bell_tower_woods": [335, 175, 135, 135],
    "route_37": [600, 400, 90, 65],
    "ruins_of_alph": [690, 410, 90, 70],
    "route_36": [700, 370, 170, 40],
    "route_35": [750, 485, 70, 80],
    "goldenrod_city": [815, 465, 185, 165],
    "goldenrod_radio_tower": [875, 325, 70, 135],
    "goldenrod_underground": [1005, 535, 75, 50],
    "route_34": [865, 635, 85, 150],
    "ilex_forest": [670, 640, 190, 260],
    "azalea_town": [845, 800, 140, 105],
    "slowpoke_well": [990, 775, 90, 115],
    "route_42": [700, 245, 595, 45],
    "mahogany_town": [1300, 225, 125, 85],
    "route_43": [1340, 115, 60, 110],
    "lake_of_rage": [1275, 15, 210, 105],
    "mahogany_hideout": [1310, 335, 90, 80],
    "route_28": [790, 0, 85, 115],
    "mt_silver": [880, 25, 195, 120],
    "mt_silver_summit": [1080, 5, 130, 75],
    "silver_trail": [985, 150, 150, 75],
    "blackthorn_city": [1395, 495, 175, 150],
    "dragons_den": [1395, 660, 110, 75],
}


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    version = args[0] if args else "v2"
    src = Image.open(Path(__file__).parent / "candidats" / f"{version}.png").convert("RGB")
    w = round(src.width * H / src.height)
    img = src.resize((w, H), Image.LANCZOS)
    img.save(ROOT / "assets/ui/map/johto_placeholder.webp", "WEBP", quality=90, method=6)
    sx = w / 1586
    zones = {}
    for zid, (x, y, aw, ah) in AREAS_1586.items():
        x0, x1 = round(x * sx), round((x + aw) * sx)
        zones[zid] = {"area": [x0, y, min(x1, w) - x0, min(ah, H - y)]}
    data = {
        "_comment": (
            f"Rectangles [x, y, w, h] des zones de Johto sur assets/ui/map/johto_placeholder.webp "
            f"({w}x{H}, illustration peinte posée par tools/art/carte_johto/poser_carte.py d'après "
            "tools/art/carte_johto/guide_disposition.png et le style de la carte de Kanto). "
            "Seule la géométrie vit ici ; l'identité des zones est dans data/world/zones.json."
        ),
        "image": "res://assets/ui/map/johto_placeholder.webp",
        "image_size": [w, H],
        "zones": zones,
    }
    out = ROOT / "assets/ui/map/johto_placeholder_areas.json"
    out.write_text(json.dumps(data, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
    if "--apercu" in sys.argv:
        dst = sys.argv[sys.argv.index("--apercu") + 1]
        d = ImageDraw.Draw(img)
        for zid, z in zones.items():
            x, y, aw, ah = z["area"]
            d.rectangle((x, y, x + aw, y + ah), outline=(255, 40, 40), width=2)
            d.text((x + 3, y + 2), zid, fill=(255, 255, 0))
        img.save(dst)
    print(version, w, H, len(zones), "zones")


if __name__ == "__main__":
    main()
