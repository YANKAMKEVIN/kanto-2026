extends GutTest
## Attaques de Johto, lot 2 : Clonage, Ténacité, Rune Protect ([GuardRules], règles modernes
## [D], `docs/tech/attaques-johto.md` §3).
##
## Tirages (voir `battle_kit_j12.gd`) : IA adverse (roll(1)), puis pour chaque Pokémon qui agit :
## précision, critique (2 = non), aléatoire (16 = 100 %) ; une capacité qui ne rate jamais ne
## tire rien.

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


func _battle(moves: Array, draws: Array, foe_moves: Array = [&"tackle"], level: int = 30,
		foe_level: int = 10) -> Battle:
	_rng = Kit.ScriptedRng.new(Kit.draws(draws))
	var mine := Kit.mon(_data, &"rattata", level, moves)
	var foe := Kit.mon(_data, &"rattata", foe_level, foe_moves)
	return Kit.battle(_data, _rng, [mine], [foe])


func _lines(events: Array[BattleEvent]) -> String:
	var lines: PackedStringArray = []
	for event: BattleEvent in events:
		lines.append_array(_texts.lines(event, _data))
	return "\n".join(lines)


# --- Données ----------------------------------------------------------------------------------

func test_the_lot_carries_its_effects_and_no_pending_one() -> void:
	assert_eq(_data.get_errors().size(), 0, "\n".join(_data.get_errors()))
	assert_not_null(_data.get_move(&"substitute").effect_of(MoveEffect.Kind.SUBSTITUTE))
	assert_not_null(_data.get_move(&"endure").effect_of(MoveEffect.Kind.ENDURE))
	assert_eq(_data.get_move(&"safeguard").effect_of(MoveEffect.Kind.SCREEN).screen,
		&"safeguard")
	for id: StringName in [&"substitute", &"endure", &"safeguard"]:
		var move := _data.get_move(id)
		assert_eq(move.pending_effects.size(), 0, String(id))
		assert_false(move.description.contains("moteur actuel"), String(id))


# --- Clonage ------------------------------------------------------------------------------------

func test_substitute_costs_a_quarter_and_takes_the_hits() -> void:
	var battle := _battle([&"substitute"], [1, Kit.HIT])
	var mine := battle.get_player_side().active
	var cost := floori(mine.pokemon.max_hp() / 4.0)
	var events := battle.submit(BattleAction.move(0))
	var made := Kit.find(events, K.SUBSTITUTE_MADE, P)
	assert_not_null(made)
	assert_eq(made.amount, cost)
	var hit := Kit.find(events, K.SUBSTITUTE_HIT, P)
	assert_not_null(hit, "Charge frappe le clone")
	assert_null(Kit.find(events, K.DAMAGE, P))
	assert_eq(mine.pokemon.hp, mine.pokemon.max_hp() - cost, "le Pokémon ne perd que le prix")
	assert_eq(mine.substitute_hp, cost - hit.amount)
	var text := _lines(events)
	assert_true(text.contains("Rattata crée un clone !"))
	assert_true(text.contains("Le clone encaisse les dégâts à la place de Rattata !"))


func test_a_broken_substitute_disappears() -> void:
	var battle := _battle([&"substitute", &"splash"], [1, Kit.HIT, 1, Kit.HIT])
	battle.submit(BattleAction.move(0))
	var mine := battle.get_player_side().active
	mine.substitute_hp = 1
	var events := battle.submit(BattleAction.move(1))
	assert_eq(Kit.find(events, K.SUBSTITUTE_HIT, P).amount, 1)
	assert_not_null(Kit.find(events, K.SUBSTITUTE_BROKE, P))
	assert_false(mine.has_substitute())
	assert_true(_lines(events).contains("Le clone de Rattata disparaît…"))


func test_substitute_fails_twice_or_without_enough_hp() -> void:
	var battle := _battle([&"substitute"], [1, Kit.HIT, 1, Kit.HIT])
	battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(battle.submit(BattleAction.move(0)), K.FAILED, P), "déjà un clone")
	var low := _battle([&"substitute"], [1, Kit.HIT])
	var pokemon := low.get_player_side().active.pokemon
	pokemon.hp = floori(pokemon.max_hp() / 4.0)
	var events := low.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, P), "PV = prix")
	assert_null(Kit.find(events, K.SUBSTITUTE_MADE))


func test_substitute_stops_status_moves_and_side_effects() -> void:
	var battle := _battle([&"substitute"], [1, 50], [&"growl"])
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, F), "Rugissement échoue sur le clone")
	assert_null(Kit.find(events, K.STAT_CHANGED))
	assert_eq(battle.get_player_side().active.get_stage(&"atk"), 0)


func test_substitute_absorbs_fixed_damage() -> void:
	var battle := _battle([&"substitute"], [1, 50], [&"seismic_toss"])
	var mine := battle.get_player_side().active
	var events := battle.submit(BattleAction.move(0))
	assert_eq(Kit.find(events, K.SUBSTITUTE_HIT, P).amount, 10, "Frappe Atlas N10")
	assert_eq(mine.pokemon.hp, mine.pokemon.max_hp() - floori(mine.pokemon.max_hp() / 4.0))


func test_the_substitute_is_lost_on_switch() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1, Kit.HIT, 1, Kit.HIT]))
	var first := Kit.mon(_data, &"rattata", 30, [&"substitute"])
	var second := Kit.mon(_data, &"rattata", 30, [&"tackle"])
	var foe := Kit.mon(_data, &"rattata", 10, [&"tackle"])
	var battle := Kit.battle(_data, _rng, [first, second], [foe])
	battle.submit(BattleAction.move(0))
	battle.submit(BattleAction.switch_to(1))
	assert_false(battle.get_player_side().active.has_substitute())


# --- Ténacité -----------------------------------------------------------------------------------

func test_endure_leaves_one_hp_after_a_fatal_hit() -> void:
	var battle := _battle([&"endure"], [1, Kit.HIT], [&"tackle"], 10, 30)
	var mine := battle.get_player_side().active.pokemon
	mine.hp = 2
	var events := battle.submit(BattleAction.move(0))
	assert_lt(Kit.index_of(events, K.ENDURE_SET, P), Kit.index_of(events, K.DAMAGE, P),
		"priorité +4")
	assert_eq(mine.hp, 1)
	assert_gt(Kit.index_of(events, K.ENDURED, P), Kit.index_of(events, K.DAMAGE, P))
	assert_null(Kit.find(events, K.FAINTED))
	var text := _lines(events)
	assert_true(text.contains("Rattata se prépare à encaisser les coups !"))
	assert_true(text.contains("Rattata tient bon !"))


func test_endure_lasts_only_the_turn() -> void:
	var battle := _battle([&"endure", &"splash"], [1, Kit.HIT, 1, Kit.HIT], [&"tackle"], 10, 30)
	var mine := battle.get_player_side().active.pokemon
	mine.hp = 2
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(events, K.FAINTED, P))


func test_endure_in_a_row_draws_one_in_three() -> void:
	var battle := _battle([&"endure"], [1, Kit.HIT, 1, 2, Kit.HIT, 1, Kit.HIT])
	battle.submit(BattleAction.move(0))
	var second := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(second, K.FAILED, P), "2 sur 3 : raté")
	var third := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(third, K.ENDURE_SET, P), "la série repart à zéro, sans tirage")
	assert_eq(_rng.remaining(), 0, "aucun tirage de Ténacité au 3e tour")


func test_endure_also_holds_against_a_one_hit_ko() -> void:
	var battle := _battle([&"endure"], [1, 1], [&"seismic_toss"], 10, 30)
	var mine := battle.get_player_side().active.pokemon
	mine.hp = 5
	var events := battle.submit(BattleAction.move(0))
	assert_eq(mine.hp, 1)
	assert_not_null(Kit.find(events, K.ENDURED, P))


# --- Rune Protect -------------------------------------------------------------------------------

func test_safeguard_stops_status_and_confusion_for_five_turns() -> void:
	var battle := _battle([&"safeguard", &"splash"], [1, 50],
		[&"poison_powder", &"supersonic"])
	var events := battle.submit(BattleAction.move(0))
	var guarded := Kit.find(events, K.SAFEGUARDED, P)
	assert_not_null(guarded)
	assert_eq(battle.get_player_side().active.pokemon.status, StatusRules.NONE)
	var text := _lines(events)
	assert_true(text.contains("Rune Protect protège votre équipe !"))
	assert_true(text.contains("Rattata est protégé par Rune Protect !"))
	assert_eq(battle.get_player_side().screen_turns(&"safeguard"), 4)


func test_safeguard_ends_after_five_turns() -> void:
	var battle := _battle([&"safeguard", &"splash"], [1, 1, 1, 1, 1], [&"splash"])
	battle.submit(BattleAction.move(0))
	for turn: int in range(2, 5):
		battle.submit(BattleAction.move(1))
	var fifth := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(fifth, K.SCREEN_ENDED, P))
	assert_true(_lines(fifth).contains("L'effet de Rune Protect prend fin pour votre équipe."))


func test_safeguard_keeps_secondary_effects_silent() -> void:
	var battle := _battle([&"safeguard"], [1, Kit.HIT, 1], [&"thunder_shock"])
	var events := battle.submit(BattleAction.move(0))
	assert_null(Kit.find(events, K.SAFEGUARDED), "Éclair : la paralysie se tait")
	assert_eq(battle.get_player_side().active.pokemon.status, StatusRules.NONE)


# --- IA -------------------------------------------------------------------------------------------

func test_the_ai_uses_the_lot_sensibly() -> void:
	var own := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), [&"normal"])
	var foe := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), [&"normal"])
	var substitute := _data.get_move(&"substitute")
	assert_true(BattleAI.status_has_effect(substitute, own, foe))
	own.substitute_hp = 5
	assert_false(BattleAI.status_has_effect(substitute, own, foe), "déjà un clone")
	foe.substitute_hp = 5
	assert_false(BattleAI.status_has_effect(_data.get_move(&"growl"), own, foe),
		"Rugissement sur un clone")
	var endure := _data.get_move(&"endure")
	assert_true(BattleAI.status_has_effect(endure, own, foe))
	own.endure_chain = 1
	assert_false(BattleAI.status_has_effect(endure, own, foe))
