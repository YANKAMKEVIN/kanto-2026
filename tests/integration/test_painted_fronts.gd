extends GutTest
## Devant peint des comptoirs (data/world/painted_fronts.json, retour de Kevin du 2026-12-02) :
## chaque comptoir déclaré est un comptoir bloquant du fond, et la vendeuse derrière passe sous
## son devant pendant que le joueur devant lui passe dessus (tri par les pieds dans Entities).


func _maps() -> Array[StringName]:
	var parsed: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(PaintedFronts.DATA_PATH))
	var ids: Array[StringName] = []
	for id: String in (parsed["maps"] as Dictionary):
		ids.append(StringName(id))
	return ids


func _load(id: StringName) -> GameMap:
	var map := (load("res://game/world/maps/%s.tscn" % id) as PackedScene).instantiate() as GameMap
	add_child_autofree(map)
	return map


func test_data_lists_known_counters() -> void:
	var ids := _maps()
	assert_true(ids.has(&"goldenrod_dept_store_1f"), "le comptoir signalé par Kevin est traité")
	for id: StringName in ids:
		var map := _load(id)
		var shell := map.get_node(^"Shell") as Sprite2D
		var tex_rect := Rect2i(Vector2i.ZERO, Vector2i(shell.texture.get_size()))
		for front: PaintedFronts.Front in PaintedFronts.fronts_for(id):
			assert_true(tex_rect.encloses(front.rect), "%s : devant dans le fond" % id)
			var t := Grid.TILE_SIZE
			# Le comptoir occupe des cases bloquées sur toute la largeur du devant.
			for x: int in range(front.rect.position.x / t, front.rect.end.x / t):
				assert_true(map.blocked_cells.has(Vector2i(x, front.row)),
					"%s : case (%d, %d) du comptoir bloquée" % [id, x, front.row])
			# Le haut ne cache pas plus de 48 px d'un personnage juste derrière (pieds au haut
			# de la rangée), et le devant couvre la rangée du comptoir.
			assert_true(front.rect.position.y >= front.row * t - 48, "%s : haut du devant" % id)
			assert_true(front.rect.end.y >= (front.row + 1) * t, "%s : bas du devant" % id)


func test_sprites_sort_between_clerk_and_player() -> void:
	for id: StringName in _maps():
		var map := _load(id)
		var entities := map.get_node(^"Entities")
		var fronts := PaintedFronts.fronts_for(id)
		for i: int in fronts.size():
			var sprite := entities.get_node_or_null(
				NodePath("%s%d" % [PaintedFronts.NODE_PREFIX, i])) as Sprite2D
			assert_not_null(sprite, "%s : devant %d créé dans Entities" % [id, i])
			if sprite == null:
				continue
			var front := fronts[i]
			assert_eq(sprite.region_rect, Rect2(front.rect), "%s : région du fond" % id)
			# Le dessin tombe exactement sur le fond.
			assert_eq(sprite.position + sprite.offset, Vector2(front.rect.position), "%s : en place" % id)
			var behind := Grid.cell_to_world(Vector2i(0, front.row - 1)).y
			var in_front := Grid.cell_to_world(Vector2i(0, front.row + 1)).y
			assert_lt(behind, sprite.position.y, "%s : derrière passe dessous" % id)
			assert_gt(in_front, sprite.position.y, "%s : devant passe dessus" % id)


func test_hostess_of_goldenrod_is_behind_counter() -> void:
	var map := _load(&"goldenrod_dept_store_1f")
	var hostess: Npc = null
	for npc: Npc in map.get_npcs():
		if npc.get_id() == &"hostess":
			hostess = npc
	assert_not_null(hostess)
	var front := map.get_node(NodePath("Entities/%s0" % PaintedFronts.NODE_PREFIX)) as Node2D
	assert_lt(hostess.position.y, front.position.y, "l'hôtesse est triée derrière le comptoir")


func test_attach_is_idempotent_and_ignores_other_maps() -> void:
	var map := _load(&"goldenrod_dept_store_1f")
	var before := map.get_node(^"Entities").get_child_count()
	PaintedFronts.attach(map, &"goldenrod_dept_store_1f")
	assert_eq(map.get_node(^"Entities").get_child_count(), before)
	assert_true(PaintedFronts.fronts_for(&"pewter_mart").is_empty(),
		"les comptoirs objets (Boutiques, Centres) sont déjà triés")
