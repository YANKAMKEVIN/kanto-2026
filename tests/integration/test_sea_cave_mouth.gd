extends GutTest
## Bouche de grotte marine (Irisia, Oliville) : l'image est rognée à droite pour que la roche
## peinte ne couvre pas la case praticable devant l'entrée (bug signalé par Kevin sur S24 le
## 2026-12-08 : la découpe n'était pas enregistrée avec la carte).

const TILE: float = 96.0
## Carte → colonne de la bouche `E` (la case praticable devant est la colonne suivante).
const MOUTHS: Dictionary = {
	"res://game/world/maps/cianwood_city.tscn": 4,
	"res://game/world/maps/olivine_city.tscn": 10,
}


func test_mouth_rock_stops_before_the_walkable_cell() -> void:
	for path: String in MOUTHS:
		var map := (load(path) as PackedScene).instantiate()
		var mouth := map.get_node(^"JohAmbDecals/SeaCaveMouth") as Node2D
		assert_not_null(mouth, path)
		if mouth != null:
			var sprite := mouth.get_node(^"Sprite") as Sprite2D
			assert_true(sprite.region_enabled, "%s : image rognée" % path)
			var right := mouth.position.x + sprite.offset.x + sprite.region_rect.size.x
			var walkable_left := (int(MOUTHS[path]) + 1) * TILE
			assert_lt(right, walkable_left + TILE * 0.25,
				"%s : la roche s'arrête au bord de la case devant la bouche" % path)
		map.free()
