extends GutTest
## Attaques de Johto, lot 3b : états qui durent et relais ([JohtoStateRules], règles modernes
## [D], `docs/tech/attaques-johto.md` §5).
##
## Tirages (voir `battle_kit_j12.gd`) : IA adverse (roll(1) avec une capacité), puis pour chaque
## Pokémon qui agit : précision, critique (2 = non), aléatoire (16 = 100 %) ; une capacité qui ne
## rate jamais ne tire rien. Par défaut, l'adversaire (niveau 40, plus rapide) joue Trempette.

const Kit := preload("res://tests/helpers/battle_kit_j12.gd")
const K := BattleEvent.Kind
const P := BattleEvent.SideId.PLAYER
const F := BattleEvent.SideId.FOE
const LOT: Array[StringName] = [&"baton_pass", &"mean_look", &"perish_song", &"curse",
	&"encore", &"transform", &"conversion", &"conversion_2", &"destiny_bond", &"psych_up",
	&"mist", &"heal_bell"]

var _data: PokemonData
var _texts: BattleText
var _rng: Kit.ScriptedRng


func before_all() -> void:
	_data = PokemonData.new()
	_data.load_dir()
	_texts = BattleText.new()
	_texts.load_file()


func _battle(moves: Array, draws: Array, foe_moves: Array = [&"splash"], level: int = 30,
		foe_level: int = 40, foe_species: StringName = &"rattata",
		species: StringName = &"rattata") -> Battle:
	_rng = Kit.ScriptedRng.new(Kit.draws(draws))
	var mine := Kit.mon(_data, species, level, moves)
	var foe := Kit.mon(_data, foe_species, foe_level, foe_moves)
	return Kit.battle(_data, _rng, [mine], [foe])


func _lines(events: Array[BattleEvent]) -> String:
	var lines: PackedStringArray = []
	for event: BattleEvent in events:
		lines.append_array(_texts.lines(event, _data))
	return "\n".join(lines)


func _types(species: StringName) -> Array[StringName]:
	return _data.get_species(species).types


# --- Données ----------------------------------------------------------------------------------

func test_no_move_is_left_without_effect() -> void:
	assert_eq(_data.get_errors().size(), 0, "\n".join(_data.get_errors()))
	for id: StringName in LOT:
		assert_gt(_data.get_move(id).effects.size(), 0, String(id))
	for id: StringName in _data.get_move_ids():
		var move := _data.get_move(id)
		assert_eq(move.pending_effects.size(), 0, "%s : %s" % [id, move.pending_effects])
		assert_false(move.description.contains("moteur actuel"), String(id))
	var items := ItemLibrary.new()
	items.load_dir()
	var guard := items.get_item(&"guard_spec")
	assert_eq(guard.battle_use, ItemData.BATTLE_USE_MIST)
	assert_false(guard.description.contains("moteur actuel"))


# --- Morphing -----------------------------------------------------------------------------------

func test_transform_copies_types_stats_and_moves_with_five_pp() -> void:
	# Gastly (deux capacités) : IA roll(2) à chaque tour ; au tour 2, le Pokémon métamorphosé a
	# la Vitesse de Gastly : égalité, un roll(2) de plus.
	var battle := _battle([&"transform"], [1, 1, 1], [&"splash", &"lick"], 30, 30, &"gastly")
	var mine := battle.get_player_side().active
	var foe := battle.get_foe_side().active
	var events := battle.submit(BattleAction.move(0))
	var transformed := Kit.find(events, K.TRANSFORMED, P)
	assert_not_null(transformed)
	assert_eq(transformed.species_id, &"gastly")
	assert_true(_lines(events).contains("Rattata se métamorphose en Fantominus !"),
		_lines(events))
	assert_eq(mine.types, foe.types)
	assert_eq(mine.effective_stat(&"spa"), foe.effective_stat(&"spa"))
	assert_eq(mine.moves.size(), 2)
	assert_eq(mine.moves[1].move_id, &"lick")
	assert_eq(mine.moves[1].pp, 5)
	assert_eq(mine.pokemon.moves.size(), 1, "les capacités du Pokémon ne changent pas")
	assert_eq(mine.pokemon.moves[0].move_id, &"transform")
	var views := BattleViews.player_moves(battle, _data, _texts)
	assert_eq(views.size(), 2, "le joueur voit les capacités copiées")
	battle.submit(BattleAction.move(0))
	assert_eq(mine.moves[0].pp, 4, "les PP copiés baissent")
	assert_eq(mine.pokemon.moves[0].pp, mine.pokemon.moves[0].max_pp - 1)
	assert_eq(_rng.remaining(), 0)


func test_transform_fails_against_a_substitute() -> void:
	var battle := _battle([&"transform"], [1])
	battle.get_foe_side().active.substitute_hp = 10
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, P))
	assert_false(battle.get_player_side().active.is_transformed())


# --- Conversion 1 et 2 --------------------------------------------------------------------------

func test_conversion_takes_the_types_of_the_target() -> void:
	var battle := _battle([&"conversion"], [1], [&"splash"], 30, 30, &"gastly")
	var events := battle.submit(BattleAction.move(0))
	assert_eq(battle.get_player_side().active.types, _types(&"gastly"))
	assert_true(_lines(events).contains("Rattata prend le type Spectre / Poison !"),
		_lines(events))


func test_conversion_2_picks_a_type_that_resists_the_last_move() -> void:
	var battle := _battle([&"conversion_2"], [1, Kit.HIT, 1], [&"tackle"], 30, 40)
	var options := JohtoStateRules.conversion_2_types(_data.get_type_chart(), &"normal",
		_types(&"rattata"))
	assert_true(options.has(&"ghost") and options.has(&"rock"), str(options))
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.TYPE_CHANGED, P))
	assert_eq(battle.get_player_side().active.types, [options[0]])


func test_conversion_2_fails_before_the_target_has_moved() -> void:
	var battle := _battle([&"conversion_2"], [1], [&"splash"], 30, 10)
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, P))


# --- Regard Noir --------------------------------------------------------------------------------

func test_mean_look_keeps_the_player_from_switching_and_fleeing() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var bench := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var foe := Kit.mon(_data, &"rattata", 40, [&"mean_look"])
	var battle := Kit.battle(_data, _rng, [mine, bench], [foe])
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.ESCAPE_BLOCKED, P))
	assert_true(_lines(events).contains("Rattata ne peut plus s'enfuir !"))
	assert_true(battle.is_player_trapped())
	assert_false(battle.is_legal(BattleAction.switch_to(1)))
	assert_false(battle.is_legal(BattleAction.run()))
	var views := BattleViews.party(battle, _data, _texts, true)
	assert_true(views[1].can_send, "Relais passe outre")


# --- Requiem ------------------------------------------------------------------------------------

func test_perish_song_knocks_out_both_after_three_turns() -> void:
	var battle := _battle([&"perish_song", &"splash"], [1, 1, 1, 1])
	var first := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(first, K.PERISH_STARTED, P))
	assert_eq(Kit.find(first, K.PERISH_COUNT, P).amount, 3)
	assert_eq(Kit.find(first, K.PERISH_COUNT, F).amount, 3)
	battle.submit(BattleAction.move(1))
	var third := battle.submit(BattleAction.move(1))
	assert_eq(Kit.find(third, K.PERISH_COUNT, P).amount, 1)
	assert_true(_lines(third).contains("Compte à rebours de Rattata : 1 !"), _lines(third))
	var last := battle.submit(BattleAction.move(1))
	assert_eq(Kit.count(last, K.FAINTED), 2)
	assert_eq(battle.get_outcome(), Battle.Outcome.LOSS, "les deux tombent : le joueur perd")


func test_switching_out_clears_the_perish_count() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1, 1]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"perish_song"])
	var bench := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var foe := Kit.mon(_data, &"rattata", 40, [&"splash"])
	var battle := Kit.battle(_data, _rng, [mine, bench], [foe])
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.switch_to(1))
	assert_null(Kit.find(events, K.PERISH_COUNT, P))
	assert_eq(battle.get_player_side().active.perish_count, 0)
	assert_eq(Kit.find(events, K.PERISH_COUNT, F).amount, 2)


# --- Malédiction --------------------------------------------------------------------------------

func test_curse_of_a_non_ghost_trades_speed_for_power() -> void:
	var battle := _battle([&"curse"], [1])
	battle.submit(BattleAction.move(0))
	var mine := battle.get_player_side().active
	assert_eq(mine.get_stage(&"spe"), -1)
	assert_eq(mine.get_stage(&"atk"), 1)
	assert_eq(mine.get_stage(&"def"), 1)


func test_curse_of_a_ghost_costs_half_and_hurts_each_turn() -> void:
	var battle := _battle([&"curse"], [1], [&"splash"], 30, 40, &"rattata", &"gastly")
	var mine := battle.get_player_side().active.pokemon
	var foe := battle.get_foe_side().active.pokemon
	var events := battle.submit(BattleAction.move(0))
	assert_eq(Kit.find(events, K.CURSE_PAID, P).amount, floori(mine.max_hp() / 2.0))
	assert_not_null(Kit.find(events, K.CURSED, F))
	var hurt := Kit.find(events, K.CURSE_DAMAGED, F)
	assert_eq(hurt.amount, floori(foe.max_hp() / 4.0))
	assert_true(_lines(events).contains("Rattata souffre de la malédiction !"), _lines(events))


# --- Encore -------------------------------------------------------------------------------------

func test_encore_locks_the_last_move_for_three_turns() -> void:
	# Tour 1 : IA roll(2), précision d'Encore ; puis l'IA n'a plus qu'un choix (roll(1)).
	var battle := _battle([&"encore", &"splash"], [1, 50, 1, 1], [&"splash", &"growl"])
	var foe := battle.get_foe_side().active
	var first := battle.submit(BattleAction.move(0))
	assert_eq(Kit.find(first, K.ENCORED, F).move_id, &"splash")
	assert_eq(foe.usable_moves(), [0])
	battle.submit(BattleAction.move(1))
	var third := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(third, K.ENCORE_ENDED, F))
	assert_eq(foe.usable_moves(), [0, 1])


func test_encore_fails_before_the_target_has_moved() -> void:
	var battle := _battle([&"encore"], [1, 50], [&"splash"], 30, 10)
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, P))


# --- Lien du Destin -----------------------------------------------------------------------------

func test_destiny_bond_takes_the_attacker_down() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1, Kit.HIT]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"destiny_bond"])
	mine.hp = 1
	var bench := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var foe := Kit.mon(_data, &"rattata", 10, [&"tackle"])
	var battle := Kit.battle(_data, _rng, [mine, bench], [foe])
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.DESTINY_BOND_SET, P))
	assert_not_null(Kit.find(events, K.DESTINY_BOND_TOOK, P))
	assert_true(foe.is_fainted())
	assert_true(mine.is_fainted())
	assert_eq(battle.get_outcome(), Battle.Outcome.WIN)


func test_destiny_bond_ends_when_the_user_acts_again() -> void:
	var battle := _battle([&"destiny_bond", &"splash"], [1, 1])
	battle.submit(BattleAction.move(0))
	assert_true(battle.get_player_side().active.destiny_bond)
	battle.submit(BattleAction.move(1))
	assert_false(battle.get_player_side().active.destiny_bond)


# --- Boost, Brume, Glas de Soin -----------------------------------------------------------------

func test_psych_up_copies_the_target_stages() -> void:
	var battle := _battle([&"psych_up"], [1])
	battle.get_foe_side().active.change_stage(&"atk", 2)
	battle.get_foe_side().active.change_stage(&"eva", -1)
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.STATS_COPIED, P))
	assert_eq(battle.get_player_side().active.get_stage(&"atk"), 2)
	assert_eq(battle.get_player_side().active.get_stage(&"eva"), -1)


func test_mist_blocks_stat_drops_from_the_foe() -> void:
	var battle := _battle([&"mist"], [1, 50], [&"growl"], 30, 10)
	var events := battle.submit(BattleAction.move(0))
	assert_eq(Kit.find(events, K.SCREEN_STARTED, P).move_id, &"mist")
	assert_not_null(Kit.find(events, K.SAFEGUARDED, P))
	assert_eq(battle.get_player_side().active.get_stage(&"atk"), 0)
	var text := _lines(events)
	assert_true(text.contains("Brume protège votre équipe !"), text)
	assert_true(text.contains("Rattata est protégé par Brume !"), text)


func test_guard_spec_raises_mist() -> void:
	var items := ItemLibrary.new()
	items.load_dir()
	_rng = Kit.ScriptedRng.new(Kit.draws([1]))
	var battle := Kit.battle(_data, _rng, [Kit.mon(_data, &"rattata", 30, [&"splash"])],
		[Kit.mon(_data, &"rattata", 40, [&"splash"])], "", BattleRules.for_wild(items))
	var action := BattleAction.use_item(&"guard_spec")
	assert_true(battle.is_legal(action))
	var events := battle.submit(action)
	assert_eq(Kit.find(events, K.SCREEN_STARTED, P).move_id, &"mist")
	assert_gt(battle.get_player_side().screen_turns(&"mist"), 0)


func test_heal_bell_cures_the_whole_team() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"heal_bell"])
	mine.status = StatusRules.POISON
	var bench := Kit.mon(_data, &"rattata", 30, [&"splash"])
	bench.status = StatusRules.BURN
	var foe := Kit.mon(_data, &"rattata", 40, [&"splash"])
	var battle := Kit.battle(_data, _rng, [mine, bench], [foe])
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.BELL_RANG, P))
	assert_eq(Kit.count(events, K.STATUS_CURED), 2)
	assert_eq(mine.status, StatusRules.NONE)
	assert_eq(bench.status, StatusRules.NONE)
	assert_null(Kit.find(events, K.STATUS_DAMAGED), "plus de poison en fin de tour")
	assert_true(_lines(events).contains("Un carillon apaisant retentit !"))


func test_heal_bell_fails_when_nobody_is_hurt() -> void:
	var battle := _battle([&"heal_bell"], [1])
	assert_not_null(Kit.find(battle.submit(BattleAction.move(0)), K.FAILED, P))


# --- Relais -------------------------------------------------------------------------------------

func test_baton_pass_hands_stages_and_substitute_to_the_chosen_pokemon() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"baton_pass"])
	var first_bench := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var chosen := Kit.mon(_data, &"rattata", 31, [&"splash"])
	var foe := Kit.mon(_data, &"rattata", 40, [&"splash"])
	var battle := Kit.battle(_data, _rng, [mine, first_bench, chosen], [foe])
	var old := battle.get_player_side().active
	old.change_stage(&"atk", 2)
	old.substitute_hp = 12
	var action := BattleAction.move(0)
	action.target = 2
	var events := battle.submit(action)
	assert_not_null(Kit.find(events, K.BATON_PASSED, P))
	assert_lt(Kit.index_of(events, K.BATON_PASSED, P), Kit.index_of(events, K.SENT_OUT, P))
	var active := battle.get_player_side().active
	assert_eq(active.pokemon, chosen)
	assert_eq(active.get_stage(&"atk"), 2)
	assert_eq(active.substitute_hp, 12)
	assert_true(battle.get_participants().has(chosen))
	assert_true(_lines(events).contains("Rattata passe le relais !"))


func test_baton_pass_fails_without_a_teammate() -> void:
	var battle := _battle([&"baton_pass"], [1])
	assert_not_null(Kit.find(battle.submit(BattleAction.move(0)), K.FAILED, P))


# --- IA -----------------------------------------------------------------------------------------

func test_ai_knows_when_the_lot_is_useful() -> void:
	var own := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), _types(&"rattata"))
	var foe := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), _types(&"rattata"))
	assert_false(BattleAI.status_has_effect(_data.get_move(&"conversion"), own, foe),
		"mêmes types")
	assert_false(BattleAI.status_has_effect(_data.get_move(&"encore"), own, foe),
		"rien à répéter")
	foe.last_move_slot = 0
	assert_true(BattleAI.status_has_effect(_data.get_move(&"encore"), own, foe))
	assert_true(BattleAI.status_has_effect(_data.get_move(&"perish_song"), own, foe))
	foe.perish_count = 2
	assert_false(BattleAI.status_has_effect(_data.get_move(&"perish_song"), own, foe))
	assert_false(BattleAI.status_has_effect(_data.get_move(&"heal_bell"), own, foe))
	own.pokemon.status = StatusRules.POISON
	assert_true(BattleAI.status_has_effect(_data.get_move(&"heal_bell"), own, foe))
	assert_false(BattleAI.status_has_effect(_data.get_move(&"baton_pass"), own, foe))
	own.change_stage(&"spa", 1)
	assert_true(BattleAI.status_has_effect(_data.get_move(&"baton_pass"), own, foe))
