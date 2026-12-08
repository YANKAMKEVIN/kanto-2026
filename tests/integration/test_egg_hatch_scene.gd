extends GutTest
## Cinématique d'éclosion (2026-12-08, demande de Kevin ; dossier JOH-01 §7, « scène
## d'éclosion ») : [method EvolutionDirector.play_hatch] joue l'écran d'évolution en mode œuf,
## non annulable ; les données éclosent au moment de la transformation (une fois, jamais si
## l'éclosion est refusée), aucune évolution comptée au Pokédex ; la vue ne révèle rien de
## l'espèce avant l'éclosion (EggRules). Écran réel : l'œuf peint, qui tremble de plus en plus
## sans alterner de silhouettes, pas d'ARRÊTER, puis le Pokémon au flash.

const GAME_STATE := preload("res://game/autoload/game_state.gd")
const FakeScreen := preload("res://tests/helpers/fake_evolution_screen.gd")
const SCENE := preload("res://game/ui/evolution/evolution_screen.tscn")
const TweenClock := preload("res://tests/helpers/tween_clock.gd")

var _data: PokemonData
var _texts: BattleText
var _state: Node
var _director: EvolutionDirector


func before_each() -> void:
	_data = PokemonData.new()
	_data.load_dir()
	_texts = BattleText.new()
	_texts.load_file()
	_state = GAME_STATE.new()
	add_child_autofree(_state)
	_director = EvolutionDirector.new()
	_director.speed_scale = 0.0
	add_child_autofree(_director)
	_director.setup(_state, _data, _texts, null)


func after_each() -> void:
	Haptics.reset()


func _party_with_egg() -> Party:
	var party := Party.new()
	party.add(PokemonFactory.create(_data, &"pikachu", 20, GameRng.new(7)))
	party.add(EggRules.create(_data, &"togepi", 1, GameRng.new(3)))
	return party


func _hatcher(egg: Pokemon) -> Callable:
	return func() -> bool: return EggRules.hatch(egg, _state, &"ilex_forest")


func test_play_hatch_plays_the_screen_and_hatches_at_the_transformation() -> void:
	var screen := FakeScreen.new()
	screen.back = _director.handle_back
	screen.cancel = true
	add_child_autofree(screen)
	_director.set_screen(screen)
	var party := _party_with_egg()
	var egg := party.get_at(1)
	var at_transform: Array[bool] = []
	screen.probe = func() -> void: at_transform.append(egg.is_egg())
	var hatched := await _director.play_hatch(1, party, _hatcher(egg))
	assert_true(hatched)
	assert_eq(screen.calls, ["open", "present", "transform", "reveal", "close"] as Array[String],
		"retour Android sans effet : jamais revert")
	assert_eq(at_transform, [true] as Array[bool], "encore un œuf pendant la transformation")
	assert_false(egg.is_egg(), "éclos après")
	assert_eq(egg.species_id, &"togepi", "même espèce")
	assert_eq(egg.origin, Pokemon.Origin.EGG)
	assert_true(_state.pokedex.is_caught(&"togepi"), "Pokédex : capturé")
	assert_false(_director.is_playing())


func test_the_view_reveals_nothing_of_the_species_before_the_hatch() -> void:
	var screen := FakeScreen.new()
	add_child_autofree(screen)
	_director.set_screen(screen)
	var party := _party_with_egg()
	await _director.play_hatch(1, party, _hatcher(party.get_at(1)))
	var view: EvolutionView = screen.views[0]
	assert_true(view.hatch)
	assert_false(view.cancellable, "pas d'ARRÊTER")
	assert_eq(view.pokemon_name, EggRules.NAME)
	assert_eq(view.from_name, EggRules.NAME)
	assert_eq(view.from_dex, 0, "pas d'artwork de l'espèce avant l'éclosion")
	assert_eq(view.into_name, "Togepi")
	assert_eq(view.started_text, "Hein ? L'Œuf bouge !")
	assert_eq(view.finished_text, "L'Œuf a éclos ! C'est un Togepi !")


func test_without_a_screen_the_egg_hatches_at_once() -> void:
	var party := _party_with_egg()
	assert_true(await _director.play_hatch(1, party, _hatcher(party.get_at(1))))
	assert_false(party.get_at(1).is_egg())


func test_a_refused_hatch_changes_nothing_and_a_non_egg_is_ignored() -> void:
	var party := _party_with_egg()
	var refused := func() -> bool: return false
	assert_false(await _director.play_hatch(1, party, refused), "éclosion refusée")
	assert_true(party.get_at(1).is_egg())
	assert_false(await _director.play_hatch(0, party, _hatcher(party.get_at(0))),
		"Pikachu n'est pas un œuf")
	assert_false(await _director.play_hatch(5, party, _hatcher(party.get_at(1))), "place vide")


func test_hatch_wobble_rises_and_ends_still() -> void:
	assert_eq(EvolutionScreen.hatch_wobble(0.0), 0.0, "immobile au départ")
	assert_eq(EvolutionScreen.hatch_wobble(1.0), 0.0, "immobile au terme (le flash)")
	var early := 0.0
	var late := 0.0
	for i: int in 200:
		var p := i / 1000.0
		early = maxf(early, absf(EvolutionScreen.hatch_wobble(p)))
		late = maxf(late, absf(EvolutionScreen.hatch_wobble(0.8 + p)))
	assert_true(late > early * 2.0, "secousses plus fortes à la fin (%f, %f)" % [early, late])
	assert_true(late <= UiTokens.HATCH_WOBBLE_ANGLE)


func test_the_real_screen_shakes_the_egg_without_stop_and_reveals_the_pokemon() -> void:
	var screen := SCENE.instantiate() as EvolutionScreen
	add_child_autofree(screen)
	_director.speed_scale = 1.0
	_director.set_screen(screen)
	var party := _party_with_egg()
	var clock := TweenClock.new(get_tree())
	var box: Array = [false, false]
	var runner := func() -> void:
		box[1] = await _director.play_hatch(1, party, _hatcher(party.get_at(1)))
		box[0] = true
	runner.call()
	clock.call(&"run_until", func() -> bool: return screen.is_transforming(), 10.0)
	assert_false(screen.is_stop_active(), "pas d'ARRÊTER")
	var rotations: Array[float] = []
	var swaps := 0
	clock.call(&"run_until", func() -> bool:
		rotations.append(screen.get_art_rotation())
		if screen.is_showing_new_form():
			swaps += 1
		return not screen.is_transforming(), 10.0)
	assert_eq(swaps, 0, "l'œuf ne laisse jamais voir le Pokémon pendant la transformation")
	assert_true(rotations.any(func(r: float) -> bool: return absf(r) > 0.05), "il tremble")
	clock.call(&"run_until", func() -> bool: return screen.is_waiting_touch(), 10.0)
	assert_true(screen.is_showing_new_form(), "le Pokémon au flash")
	assert_eq(screen.get_art_rotation(), 0.0, "droit à la révélation")
	assert_eq(screen.get_name_text(), "TOGEPI")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(960, 540)
	screen._input(touch)
	clock.call(&"run_until", func() -> bool: return box[0], 10.0)
	clock.release()
	assert_true(box[1], "éclos")
	assert_false(party.get_at(1).is_egg())
