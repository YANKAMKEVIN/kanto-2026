extends GutTest
## Attaques de Johto, lot 1 : la météo (Danse Pluie, Zénith, Tempête de Sable) et les capacités
## qui en dépendent (Fatal-Foudre, Lance-Soleil, Synthèse) ; [WeatherRules], règles modernes [D].
##
## Tirages (voir `battle_kit_j12.gd`) : IA adverse (roll(1)), puis pour chaque Pokémon qui agit :
## précision, critique (2 = non), aléatoire (16 = 100 %) ; une capacité qui ne rate jamais ne
## tire rien. Le Rattata N30 du joueur agit toujours avant le Rattata N10.

const Kit := preload("res://tests/helpers/battle_kit_j12.gd")
const K := BattleEvent.Kind
const P := BattleEvent.SideId.PLAYER
const F := BattleEvent.SideId.FOE

var _data: PokemonData
var _texts: BattleText
var _rng: Kit.ScriptedRng


func before_all() -> void:
	_data = PokemonData.new()
	_data.load_dir()
	_texts = BattleText.new()
	_texts.load_file()


func _battle(moves: Array, draws: Array, foe_moves: Array = [&"splash"],
		foe_species: StringName = &"rattata") -> Battle:
	_rng = Kit.ScriptedRng.new(Kit.draws(draws))
	var mine := Kit.mon(_data, &"rattata", 30, moves)
	var foe := Kit.mon(_data, foe_species, 10, foe_moves)
	return Kit.battle(_data, _rng, [mine], [foe])


func _lines(events: Array[BattleEvent]) -> String:
	var lines: PackedStringArray = []
	for event: BattleEvent in events:
		lines.append_array(_texts.lines(event, _data))
	return "\n".join(lines)


func _battler(species: StringName, level: int = 30) -> Battler:
	var pokemon := Kit.mon(_data, species, level, [&"tackle"])
	return Battler.new(pokemon, _data.get_species(species).types)


func _damage(move_id: StringName, weather: StringName, defender: StringName = &"rattata") -> int:
	var result := DamageCalc.compute(_battler(&"rattata"), _battler(defender),
		_data.get_move(move_id), _data.get_type_chart(), Kit.ScriptedRng.new([50, 2, 16]), true,
		weather)
	return result.amount


# --- Données ----------------------------------------------------------------------------------

func test_weather_moves_carry_their_effect_and_no_pending_one() -> void:
	assert_eq(_data.get_errors().size(), 0, "\n".join(_data.get_errors()))
	var expected := {&"rain_dance": &"rain", &"sunny_day": &"sun", &"sandstorm": &"sandstorm"}
	for id: StringName in expected:
		var move := _data.get_move(id)
		assert_eq(move.effect_of(MoveEffect.Kind.WEATHER).weather, expected[id], String(id))
		assert_eq(move.pending_effects.size(), 0, String(id))
		assert_false(move.description.contains("moteur actuel"), String(id))
	var thunder := _data.get_move(&"thunder").effect_of(MoveEffect.Kind.WEATHER_ACCURACY)
	assert_eq([thunder.weather_accuracy.get(&"rain"), thunder.weather_accuracy.get(&"sun")],
		[0, 50])
	assert_eq(_data.get_move(&"solar_beam").charge_effect().instant_in, &"sun")
	for id: StringName in [&"synthesis", &"moonlight", &"morning_sun"]:
		assert_true(_data.get_move(id).effect_of(MoveEffect.Kind.HEAL).weather_heal, String(id))


func test_bad_weather_values_are_refused() -> void:
	var data := PokemonData.new()
	assert_false(data.add_moves_from_dict({"x": {"name": "X", "type": "normal",
		"category": "status", "accuracy": 0, "pp": 5, "description": "x",
		"effects": [{"kind": "weather", "weather": "hail"}]}}, "test"))
	assert_push_error("weather")
	assert_false(data.add_moves_from_dict({"y": {"name": "Y", "type": "normal",
		"category": "special", "power": 50, "accuracy": 70, "pp": 5, "description": "y",
		"effects": [{"kind": "weather_accuracy", "rain": 120}]}}, "test"))
	assert_push_error("précision")
	assert_false(data.add_moves_from_dict({"z": {"name": "Z", "type": "grass",
		"category": "special", "power": 50, "accuracy": 100, "pp": 5, "description": "z",
		"effects": [{"kind": "charge", "texts": "z", "instant_in": "fog"}]}}, "test"))
	assert_push_error("instant_in")


# --- Durée et messages ---------------------------------------------------------------------------

func test_rain_dance_lasts_five_turns_with_its_messages() -> void:
	var battle := _battle([&"rain_dance", &"splash"], [1, 1, 1, 1, 1])
	var first := battle.submit(BattleAction.move(0))
	var started := Kit.find(first, K.WEATHER_STARTED, P)
	assert_not_null(started)
	assert_eq(started.weather, &"rain")
	assert_eq(battle.get_field().weather, &"rain")
	assert_true(_lines(first).contains("Il commence à pleuvoir !"))
	assert_true(_lines(first).contains("La pluie continue de tomber."), "fin du tour 1")
	for turn: int in range(2, 5):
		var events := battle.submit(BattleAction.move(1))
		assert_not_null(Kit.find(events, K.WEATHER_CONTINUES), str(turn))
	var fifth := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(fifth, K.WEATHER_ENDED))
	assert_null(Kit.find(fifth, K.WEATHER_CONTINUES))
	assert_true(_lines(fifth).contains("La pluie s'arrête."))
	assert_eq(battle.get_field().weather, &"")
	assert_eq(_rng.remaining(), 0)


func test_the_same_weather_fails_and_another_replaces_it() -> void:
	var battle := _battle([&"sunny_day", &"rain_dance"], [1, 1, 1])
	battle.submit(BattleAction.move(0))
	var again := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(again, K.FAILED, P), "déjà du soleil")
	var rain := battle.submit(BattleAction.move(1))
	assert_eq(Kit.find(rain, K.WEATHER_STARTED, P).weather, &"rain")
	assert_eq(battle.get_field().weather_turns, WeatherRules.TURNS - 1, "cinq tours neufs")


func test_weather_starts_before_the_end_of_turn_effects() -> void:
	var battle := _battle([&"sandstorm"], [1])
	var events := battle.submit(BattleAction.move(0))
	var damaged := Kit.index_of(events, K.WEATHER_DAMAGED, P)
	assert_gt(damaged, Kit.index_of(events, K.WEATHER_CONTINUES))
	assert_gt(Kit.index_of(events, K.WEATHER_DAMAGED, F), damaged, "le joueur d'abord")


# --- Dégâts ---------------------------------------------------------------------------------------

func test_rain_and_sun_change_water_and_fire_damage() -> void:
	var water := _damage(&"water_gun", &"")
	var fire := _damage(&"ember", &"")
	assert_gt(_damage(&"water_gun", &"rain"), water, "Eau sous la pluie")
	assert_lt(_damage(&"ember", &"rain"), fire, "Feu sous la pluie")
	assert_gt(_damage(&"ember", &"sun"), fire, "Feu au soleil")
	assert_lt(_damage(&"water_gun", &"sun"), water, "Eau au soleil")
	assert_eq(_damage(&"tackle", &"rain"), _damage(&"tackle", &""), "Normal inchangé")
	assert_eq(_damage(&"water_gun", &"sandstorm"), water, "le sable ne change pas l'Eau")


func test_sandstorm_hurts_all_but_rock_ground_and_steel() -> void:
	var battle := _battle([&"sandstorm"], [1], [&"splash"], &"geodude")
	var events := battle.submit(BattleAction.move(0))
	var mine := battle.get_player_side().active.pokemon
	var damaged := Kit.find(events, K.WEATHER_DAMAGED, P)
	assert_not_null(damaged)
	assert_eq(damaged.amount, maxi(floori(mine.max_hp() / 16.0), 1))
	assert_eq(mine.hp, mine.max_hp() - damaged.amount)
	assert_null(Kit.find(events, K.WEATHER_DAMAGED, F), "Racaillou (Roche, Sol)")
	assert_true(_lines(events).contains("Rattata est fouetté par la tempête de sable !"))


func test_sandstorm_raises_the_special_defense_of_rock_types() -> void:
	assert_lt(_damage(&"water_gun", &"sandstorm", &"geodude"),
		_damage(&"water_gun", &"", &"geodude"))
	assert_eq(_damage(&"tackle", &"sandstorm", &"geodude"), _damage(&"tackle", &"", &"geodude"),
		"Défense physique inchangée")


func test_sandstorm_can_end_the_battle() -> void:
	var battle := _battle([&"sandstorm"], [1])
	battle.get_foe_side().active.pokemon.hp = 1
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAINTED, F))
	assert_eq(battle.get_outcome(), Battle.Outcome.WIN)


# --- Capacités liées à la météo -------------------------------------------------------------------

func test_thunder_never_misses_in_the_rain() -> void:
	var battle := _battle([&"rain_dance", &"thunder"], [1, 1, [2, 16]])
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(events, K.DAMAGE, F), "aucun tirage de précision")
	assert_eq(_rng.remaining(), 0)


func test_thunder_misses_more_in_the_sun() -> void:
	var battle := _battle([&"sunny_day", &"thunder"], [1, 1, 51])
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(events, K.MOVE_MISSED, P), "51 > 50 %")


func test_solar_beam_fires_at_once_in_the_sun() -> void:
	var battle := _battle([&"sunny_day", &"solar_beam"], [1, 1, Kit.HIT])
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.move(1))
	assert_null(Kit.find(events, K.CHARGE_STARTED))
	assert_not_null(Kit.find(events, K.DAMAGE, F))
	assert_eq(battle.get_locked_move(), Battle.NO_LOCK)


func test_solar_beam_is_weaker_in_the_rain() -> void:
	assert_lt(_damage(&"solar_beam", &"rain"), _damage(&"solar_beam", &""))
	assert_eq(_damage(&"solar_beam", &"sun"), _damage(&"solar_beam", &""))


func test_synthesis_heals_more_in_the_sun_and_less_in_the_rain() -> void:
	for row: Array in [[&"sunny_day", 2.0 / 3.0], [&"rain_dance", 0.25]]:
		var battle := _battle([row[0], &"synthesis"], [1, 1])
		var mine := battle.get_player_side().active.pokemon
		battle.submit(BattleAction.move(0))
		mine.hp = 1
		var healed := Kit.find(battle.submit(BattleAction.move(1)), K.HEALED, P)
		assert_eq(healed.amount, floori(mine.max_hp() * float(row[1])), String(row[0]))


func test_nobody_freezes_in_the_sun() -> void:
	var battle := _battle([&"sunny_day", &"ice_beam"], [1, 1, Kit.HIT, 1])
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.move(1))
	assert_null(Kit.find(events, K.STATUS_INFLICTED), "tirage de 10 % réussi, mais soleil")
	assert_eq(battle.get_foe_side().active.pokemon.status, StatusRules.NONE)


# --- IA -------------------------------------------------------------------------------------------

func test_the_ai_never_calls_the_weather_already_there() -> void:
	var own := _battler(&"rattata")
	var foe := _battler(&"rattata")
	var rain := _data.get_move(&"rain_dance")
	var field := BattleField.new()
	assert_true(BattleAI.status_has_effect(rain, own, foe, field))
	field.set_weather(&"rain", 3)
	assert_false(BattleAI.status_has_effect(rain, own, foe, field))
	assert_true(BattleAI.status_has_effect(_data.get_move(&"sunny_day"), own, foe, field))


func test_the_ai_weighs_the_weather() -> void:
	var own := _battler(&"rattata")
	var foe := _battler(&"rattata")
	var chart := _data.get_type_chart()
	var rain := BattleField.new()
	rain.set_weather(&"rain", 3)
	var water := _data.get_move(&"water_gun")
	assert_gt(BattleAI.score_move(water, own, foe, chart, 0, rain),
		BattleAI.score_move(water, own, foe, chart, 0))
	var thunder := _data.get_move(&"thunder")
	assert_gt(BattleAI.score_move(thunder, own, foe, chart, 0, rain),
		BattleAI.score_move(thunder, own, foe, chart, 0), "ne rate plus")
