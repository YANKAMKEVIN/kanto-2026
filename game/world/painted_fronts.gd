class_name PaintedFronts
extends RefCounted
## Devant peint des comptoirs (retour de Kevin du 2026-12-02, Grand Magasin de Doublonville).
##
## Un comptoir peint dans le fond d'un intérieur (`Shell`, z_index -3) est toujours dessiné
## sous les personnages : la vendeuse qui se tient derrière semble debout sur le plateau.
## Pour chaque comptoir listé dans [constant DATA_PATH], on redessine la partie du fond qui
## le montre ([member Sprite2D.region_rect]) dans `Entities`, triée par les pieds comme un
## personnage, à la hauteur du bas de sa rangée de cases : un personnage derrière (pieds plus
## haut) passe dessous, un personnage devant (pieds plus bas) passe dessus.
## Les comptoirs posés comme objets ([WorldProp] des Centres et des Boutiques) sont déjà triés :
## ils ne sont pas concernés.

const DATA_PATH: String = "res://data/world/painted_fronts.json"
## Préfixe des nœuds créés dans `Entities`.
const NODE_PREFIX: String = "PaintedFront"

static var _maps: Dictionary = {}
static var _loaded: bool = false


## Un devant : [member rect] en pixels du fond, [member row] rangée du comptoir.
class Front:
	var rect: Rect2i
	var row: int

	func _init(r: Rect2i, rw: int) -> void:
		rect = r
		row = rw

	## Hauteur de tri (pieds) : bas de la rangée du comptoir.
	func sort_y() -> float:
		return float((row + 1) * Grid.TILE_SIZE)


## Devants déclarés pour [param map_id] (vide si aucun).
static func fronts_for(map_id: StringName) -> Array[Front]:
	if not _loaded:
		_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary and (parsed as Dictionary).get("maps") is Dictionary:
			_maps = (parsed as Dictionary)["maps"]
		else:
			push_error("PaintedFronts : %s illisible" % DATA_PATH)
	var fronts: Array[Front] = []
	for entry: Variant in _maps.get(String(map_id), []):
		var d: Dictionary = entry
		var r: Array = d["rect"]
		fronts.append(Front.new(
			Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), int(d["row"])))
	return fronts


## Crée les devants de [param map] dans son nœud `Entities`, à partir de la texture de son
## nœud `Shell` (posé en 0, 0, non centré). Sans fond, sans `Entities` ou sans entrée : rien.
## Idempotent : un devant déjà créé n'est pas recréé.
static func attach(map: Node2D, map_id: StringName) -> void:
	var fronts := fronts_for(map_id)
	if fronts.is_empty():
		return
	var shell := map.get_node_or_null(^"Shell") as Sprite2D
	var entities := map.get_node_or_null(^"Entities") as Node2D
	if shell == null or shell.texture == null or entities == null:
		push_error("PaintedFronts : %s sans Shell ni Entities" % map_id)
		return
	for i: int in fronts.size():
		var node_name := "%s%d" % [NODE_PREFIX, i]
		if entities.has_node(NodePath(node_name)):
			continue
		entities.add_child(make_sprite(fronts[i], shell, node_name))


## Sprite d'un devant : la région du fond à sa place, origine (tri) au bas de la rangée.
static func make_sprite(front: Front, shell: Sprite2D, node_name: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = shell.texture
	sprite.texture_filter = shell.texture_filter
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = Rect2(front.rect)
	var origin := Vector2(float(front.rect.position.x), front.sort_y())
	sprite.position = shell.position + origin
	sprite.offset = Vector2(0.0, float(front.rect.position.y) - origin.y)
	return sprite
