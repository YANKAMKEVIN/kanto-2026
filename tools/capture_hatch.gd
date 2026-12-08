extends SceneTree
## Captures de la cinématique d'éclosion (2026-12-08, demande de Kevin) avec la vraie scène Boot :
## son EvolutionDirector et son EvolutionScreen en mode œuf ([method EvolutionDirector.play_hatch]),
## à vitesse réelle, sur la Route 1 sous le voile du combat. Œuf de Togepi.
##
##   godot --path . --resolution 2340x1080 --fixed-fps 30 \
##     -s res://tools/capture_hatch.gd -- --out=build/captures/eclosion
##
## Images (préfixe eclosion_) :
##   01_debut          l'œuf au centre, « Hein ? L'Œuf bouge ! »
##   02_secousses      transformation : l'œuf tremble (début)
##   03_fort           transformation au plus fort (secousses rapides, l'œuf blanchit)
##   04_flash          sommet du flash
##   05_revelation     Togepi apparaît (halo doré, onde)
##   06_fin            « TOGEPI », « L'Œuf a éclos ! C'est un Togepi ! », consigne

const FPS := 30.0
const PREFIX := "eclosion_"

var _out_dir: String = "build/captures/eclosion"
var _boot: Node
var _data: RefCounted
var _director: Node
var _done: bool = false


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.trim_prefix("--out=")
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _start() -> void:
	_boot = (load("res://game/boot.tscn") as PackedScene).instantiate()
	_boot.set(&"start_map", &"route_1")
	_boot.set(&"start_spawn", &"from_pallet_w")
	root.add_child(_boot)
	await _frames(20)
	var explo: CanvasLayer = _boot.call(&"get_hud")
	explo.call(&"hide_interact")
	explo.call(&"set_controls_visible", false)
	_build_veil()
	_data = (load("res://game/pokemon/pokemon_data.gd") as GDScript).new()
	_data.call(&"load_dir")
	_director = _boot.call(&"get_evolution_director")
	await _frames(10)
	await _hatch()
	print("CAPTURE_HATCH terminé")
	quit()


func _hatch() -> void:
	var party: RefCounted = (load("res://game/pokemon/party.gd") as GDScript).new()
	var rules := load("res://game/pokemon/egg_rules.gd") as GDScript
	var rng: RefCounted = (load("res://game/systems/random/game_rng.gd") as GDScript).new(7)
	var egg: RefCounted = rules.call(&"create", _data, &"togepi", 1, rng)
	party.call(&"add", egg)
	var state: Node = root.get_node(^"GameState")
	var hatcher := func() -> bool: return rules.call(&"hatch", egg, state, &"route_1")
	_done = false
	var runner := func() -> void:
		await _director.call(&"play_hatch", 0, party, hatcher)
		_done = true
	runner.call()
	await _seconds(1.7)
	await _shot("01_debut")
	await _seconds(0.9)
	await _shot("02_secousses")
	await _seconds(1.3)
	await _shot("03_fort")
	await _seconds(0.33)
	await _shot("04_flash")
	await _seconds(0.75)
	await _shot("05_revelation")
	await _seconds(1.3)
	await _shot("06_fin")
	await _until_done()


func _until_done() -> void:
	var guard := 0
	while not _done and guard < 1200:
		if guard % 20 == 0:
			_touch()
		await process_frame
		guard += 1
	await _seconds(0.3)


## Voile du combat sur la Route 1 (comme pendant un combat).
func _build_veil() -> void:
	var tokens := load("res://game/ui/theme/ui_tokens.gd") as GDScript
	var layer := CanvasLayer.new()
	layer.layer = tokens.LAYER_BATTLE_STAGE
	var dim := ColorRect.new()
	dim.color = Color(tokens.FADE_COLOR, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dim)
	root.add_child(layer)


func _touch() -> void:
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = pressed
		touch.position = root.get_visible_rect().size * Vector2(0.5, 0.3)
		root.push_input(touch, true)


func _shot(name: String) -> void:
	var path := _out_dir.path_join(PREFIX + name + ".png")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	root.get_texture().get_image().save_png(path)
	print("CAPTURE %s viewport=%s" % [path, root.get_visible_rect().size])


func _seconds(seconds: float) -> void:
	await _frames(roundi(seconds * FPS))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
