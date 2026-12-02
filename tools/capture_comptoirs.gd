extends SceneTree
## Captures des comptoirs à devant peint (data/world/painted_fronts.json), vrai Boot et vrais PNJ :
##   godot --path . --resolution 2340x1080 -s res://tools/capture_comptoirs.gd
## Le joueur est posé devant chaque comptoir, face à lui. Écrit dans build/captures/comptoirs/.

const OUT := "res://build/captures/comptoirs/"
var _boot: Node


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var parsed: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(PaintedFronts.DATA_PATH))
	for map_id: String in (parsed["maps"] as Dictionary):
		var fronts := PaintedFronts.fronts_for(StringName(map_id))
		for i: int in fronts.size():
			await _capture(StringName(map_id), fronts[i], i)
	quit()


func _capture(map_id: StringName, front: PaintedFronts.Front, index: int) -> void:
	if _boot != null:
		_boot.queue_free()
		await _wait(5)
	var scene: PackedScene = load("res://game/boot.tscn")
	_boot = scene.instantiate()
	_boot.start_map = map_id
	_boot.start_spawn = &"entrance" if String(map_id) in ["celadon_hotel", "celadon_restaurant", "cerulean_gym",
		"goldenrod_dept_store_1f"] else &"from_up"
	_boot.save_system = SaveSystem.new(load("res://tests/helpers/memory_file_system.gd").new(),
		"user://cap_comptoirs.json")
	root.add_child(_boot)
	await _wait(10)
	var map: GameMap = _boot.get_map()
	var col := (front.rect.position.x + front.rect.size.x / 2) / Grid.TILE_SIZE
	var cell := map.find_standing_cell(Vector2i(col, front.row + 1))
	map.spawn_player_at(_boot.get_player(), cell, Vector2i.UP)
	await _wait(20)
	var image := root.get_texture().get_image()
	var name := "%s_%d.png" % [map_id, index]
	image.save_png(ProjectSettings.globalize_path(OUT + name))
	print("CAPTURE ", name)
