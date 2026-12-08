extends GutTest
## Attaques de Johto, lot 3a : puissance et coups ([JohtoMoveRules], règles modernes [D],
## `docs/tech/attaques-johto.md` §4).
##
## Tirages (voir `battle_kit_j12.gd`) : IA adverse (roll(1)), puis pour chaque Pokémon qui agit :
## précision, critique (2 = non), aléatoire (16 = 100 %) ; une capacité qui ne rate jamais ne
## tire rien. Trempette (adversaire) ne tire rien.

const Kit := preload("res://tests/helpers/battle_kit_j12.gd")
const K := BattleEvent.Kind
const P := BattleEvent.SideId.PLAYER
const F := BattleEvent.SideId.FOE
const LOT: Array[StringName] = [&"flail", &"reversal", &"rollout", &"false_swipe", &"pursuit",
	&"rapid_spin", &"beat_up", &"future_sight", &"ancient_power", &"snore", &"mirror_coat",
	&"lock_on", &"foresight"]
## Un coup sans tirage de précision (critique non, aléatoire 100 %).
const SURE: Array[int] = [2, 16]

var _data: PokemonData
var _texts: BattleText
var _rng: Kit.ScriptedRng


## IA qui rappelle toujours son Pokémon (Poursuite contre un changement adverse).
class SwitchAi:
	extends BattleAI

	func choose(_own: BattleSide, _foe: BattleSide, _rng: GameRng, _data: PokemonData = null,
			_field: BattleField = null) -> BattleAction:
		return BattleAction.switch_to(1)


func before_all() -> void:
	_data = PokemonData.new()
	_data.load_dir()
	_texts = BattleText.new()
	_texts.load_file()


func _battle(moves: Array, draws: Array, foe_moves: Array = [&"splash"], level: int = 30,
		foe_level: int = 40, foe_species: StringName = &"rattata") -> Battle:
	_rng = Kit.ScriptedRng.new(Kit.draws(draws))
	var mine := Kit.mon(_data, &"rattata", level, moves)
	var foe := Kit.mon(_data, foe_species, foe_level, foe_moves)
	return Kit.battle(_data, _rng, [mine], [foe])


func _lines(events: Array[BattleEvent]) -> String:
	var lines: PackedStringArray = []
	for event: BattleEvent in events:
		lines.append_array(_texts.lines(event, _data))
	return "\n".join(lines)


func _types(species: StringName) -> Array[StringName]:
	return _data.get_species(species).types


func _damage_to_foe(events: Array[BattleEvent]) -> int:
	var damage := Kit.find(events, K.DAMAGE, F)
	return damage.amount if damage != null else -1


# --- Données ----------------------------------------------------------------------------------

func test_the_lot_carries_its_effects_and_no_pending_one() -> void:
	assert_eq(_data.get_errors().size(), 0, "\n".join(_data.get_errors()))
	for id: StringName in LOT:
		var move := _data.get_move(id)
		assert_eq(move.pending_effects.size(), 0, String(id))
		assert_false(move.description.contains("moteur actuel"), String(id))
		assert_gt(move.effects.size(), 0, String(id))
	assert_eq(_data.get_move(&"ancient_power").effect_of(MoveEffect.Kind.OMNIBOOST).chance, 10)


func test_low_hp_power_follows_the_table() -> void:
	assert_eq(JohtoMoveRules.low_hp_power(1, 48), 200)
	assert_eq(JohtoMoveRules.low_hp_power(4, 48), 150)
	assert_eq(JohtoMoveRules.low_hp_power(9, 48), 100)
	assert_eq(JohtoMoveRules.low_hp_power(16, 48), 80)
	assert_eq(JohtoMoveRules.low_hp_power(32, 48), 40)
	assert_eq(JohtoMoveRules.low_hp_power(33, 48), 20)
	assert_eq(JohtoMoveRules.low_hp_power(100, 100), 20)
	assert_eq(JohtoMoveRules.rollout_power(30, 0), 30)
	assert_eq(JohtoMoveRules.rollout_power(30, 4), 480)
	assert_eq(JohtoMoveRules.false_swipe_cap(50, 1), 0)
	assert_eq(JohtoMoveRules.false_swipe_cap(50, 20), 19)
	assert_eq(JohtoMoveRules.false_swipe_cap(5, 20), 5)


# --- Gigotage, Contre ---------------------------------------------------------------------------

func test_flail_hits_harder_when_the_user_is_low() -> void:
	var full := _battle([&"flail"], [1, Kit.HIT])
	var strong := _damage_to_foe(full.submit(BattleAction.move(0)))
	var low := _battle([&"flail"], [1, Kit.HIT])
	low.get_player_side().active.pokemon.hp = 1
	var weak := _damage_to_foe(low.submit(BattleAction.move(0)))
	assert_gt(weak, strong * 4, "puissance 200 contre 20")


# --- Roulade ------------------------------------------------------------------------------------

func test_rollout_locks_doubles_and_spends_one_pp() -> void:
	var battle := _battle([&"rollout", &"tackle"], [1, Kit.HIT, 1, Kit.HIT], [&"splash"], 30,
		60)
	var first := _damage_to_foe(battle.submit(BattleAction.move(0)))
	assert_eq(battle.get_locked_move(), 0, "Roulade impose le tour suivant")
	assert_false(battle.is_legal(BattleAction.move(1)))
	var second := _damage_to_foe(battle.submit(BattleAction.move(0)))
	assert_gt(second, first * 3 / 2, "puissance doublée")
	var slot := battle.get_player_side().active.pokemon.moves[0]
	assert_eq(slot.pp, _data.get_move(&"rollout").pp - 1, "un seul PP pour la série")


func test_a_missed_rollout_ends_the_series() -> void:
	var battle := _battle([&"rollout"], [1, Kit.HIT, 1, 100], [&"splash"], 30, 60)
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.MOVE_MISSED, P))
	assert_eq(battle.get_locked_move(), Battle.NO_LOCK)


# --- Faux-Chage ---------------------------------------------------------------------------------

func test_false_swipe_leaves_one_hp() -> void:
	var battle := _battle([&"false_swipe"], [1, Kit.HIT])
	var foe := battle.get_foe_side().active.pokemon
	foe.hp = 3
	var events := battle.submit(BattleAction.move(0))
	assert_eq(foe.hp, 1)
	assert_null(Kit.find(events, K.FAINTED, F))


# --- Poursuite ----------------------------------------------------------------------------------

func test_pursuit_strikes_the_leaving_pokemon_twice_as_hard() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1, Kit.HIT]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var bench := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var foe := Kit.mon(_data, &"rattata", 30, [&"pursuit"])
	var battle := Kit.battle(_data, _rng, [mine, bench], [foe])
	var events := battle.submit(BattleAction.switch_to(1))
	var hit := Kit.find(events, K.DAMAGE, P)
	assert_not_null(hit)
	assert_lt(Kit.index_of(events, K.DAMAGE, P), Kit.index_of(events, K.WITHDRAWN, P),
		"le coup part avant le changement")
	assert_eq(battle.get_player_side().active.pokemon, bench)
	assert_eq(bench.hp, bench.max_hp(), "le remplaçant n'est pas touché")
	assert_lt(mine.hp, mine.max_hp())
	# Le même coup sans changement : moitié moins fort.
	_rng = Kit.ScriptedRng.new(Kit.draws([1, 1, Kit.HIT]))
	var plain := Kit.battle(_data, _rng, [Kit.mon(_data, &"rattata", 30, [&"splash"])],
		[Kit.mon(_data, &"rattata", 30, [&"pursuit"])])
	var normal := Kit.find(plain.submit(BattleAction.move(0)), K.DAMAGE, P).amount
	assert_gt(hit.amount, normal * 3 / 2)


func test_pursuit_catches_a_trainer_pokemon_being_recalled() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([Kit.HIT]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"pursuit"])
	var foe := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var reserve := Kit.mon(_data, &"rattata", 30, [&"splash"])
	var battle := Kit.battle(_data, _rng, [mine], [foe, reserve], "Test",
		BattleRules.for_trainer())
	battle.get_foe_side().ai = SwitchAi.new()
	var events := battle.submit(BattleAction.move(0))
	assert_lt(Kit.index_of(events, K.DAMAGE, F), Kit.index_of(events, K.WITHDRAWN, F))
	assert_lt(foe.hp, foe.max_hp())
	assert_eq(reserve.hp, reserve.max_hp())
	assert_eq(battle.get_foe_side().active.pokemon, reserve)


# --- Tour Rapide --------------------------------------------------------------------------------

func test_rapid_spin_frees_from_wrap_and_leech_seed() -> void:
	var battle := _battle([&"rapid_spin"], [1, Kit.HIT])
	var mine := battle.get_player_side().active
	mine.trap_turns = 3
	mine.trap_move = &"wrap"
	mine.trap_fraction = 0.125
	mine.trap_source = battle.get_foe_side().active
	mine.seed_fraction = 0.125
	var events := battle.submit(BattleAction.move(0))
	assert_eq(Kit.count(events, K.BINDING_FREED), 2)
	assert_false(mine.is_trapped())
	assert_false(mine.is_seeded())
	assert_null(Kit.find(events, K.TRAP_DAMAGED))
	assert_null(Kit.find(events, K.DRAINED))
	var text := _lines(events)
	assert_true(text.contains("Rattata se libère de Ligotage !"), text)
	assert_true(text.contains("Rattata se libère de Vampigraine !"), text)


# --- Baston -------------------------------------------------------------------------------------

func test_beat_up_hits_once_per_healthy_member() -> void:
	_rng = Kit.ScriptedRng.new(Kit.draws([1, Kit.HIT, SURE]))
	var mine := Kit.mon(_data, &"rattata", 30, [&"beat_up"])
	var healthy := Kit.mon(_data, &"rattata", 30, [&"tackle"])
	var fainted := Kit.mon(_data, &"rattata", 30, [&"tackle"])
	fainted.hp = 0
	var poisoned := Kit.mon(_data, &"rattata", 30, [&"tackle"])
	poisoned.status = StatusRules.POISON
	var foe := Kit.mon(_data, &"rattata", 60, [&"splash"])
	var battle := Kit.battle(_data, _rng, [mine, healthy, fainted, poisoned], [foe])
	var events := battle.submit(BattleAction.move(0))
	assert_eq(Kit.count(events, K.DAMAGE), 2)
	assert_eq(Kit.find(events, K.MULTI_HIT, F).amount, 2)
	assert_eq(_rng.remaining(), 0)
	var species := _data.get_species(&"rattata")
	var party := battle.get_player_side().party
	var expected := 5 + floori(species.base_stats[&"atk"] / 10.0)
	assert_eq(JohtoMoveRules.beat_up_powers(party, _data), [expected, expected])


func test_beat_up_fails_without_a_healthy_member() -> void:
	var battle := _battle([&"beat_up"], [1])
	battle.get_player_side().active.pokemon.status = StatusRules.POISON
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, P))
	assert_null(Kit.find(events, K.DAMAGE, F))


# --- Prescience ---------------------------------------------------------------------------------

func test_future_sight_strikes_two_turns_later() -> void:
	var battle := _battle([&"future_sight", &"splash"], [1, SURE, 1, 1], [&"splash"], 30, 60)
	var foe := battle.get_foe_side().active.pokemon
	var first := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(first, K.FORESEEN, P))
	assert_null(Kit.find(first, K.DAMAGE, F))
	assert_true(_lines(first).contains("Rattata prévoit une attaque !"))
	var second := battle.submit(BattleAction.move(1))
	assert_null(Kit.find(second, K.FUTURE_HIT))
	assert_eq(foe.hp, foe.max_hp())
	var third := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(third, K.FUTURE_HIT, F))
	assert_lt(Kit.index_of(third, K.FUTURE_HIT, F), Kit.index_of(third, K.DAMAGE, F))
	assert_lt(foe.hp, foe.max_hp())
	assert_true(_lines(third).contains("Rattata subit l'attaque Prescience !"))
	assert_false(battle.get_foe_side().has_future_hit())


func test_future_sight_fails_while_a_vision_is_on_its_way() -> void:
	var battle := _battle([&"future_sight"], [1, SURE, 1], [&"splash"], 30, 60)
	battle.submit(BattleAction.move(0))
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, P))


# --- Pouvoir Antique ----------------------------------------------------------------------------

func test_ancient_power_may_raise_every_stat() -> void:
	var lucky := _battle([&"ancient_power"], [1, Kit.HIT, 10], [&"splash"], 30, 60)
	var events := lucky.submit(BattleAction.move(0))
	assert_eq(Kit.count(events, K.STAT_CHANGED), 5)
	var mine := lucky.get_player_side().active
	for stat: StringName in JohtoMoveRules.OMNIBOOST_STATS:
		assert_eq(mine.get_stage(stat), 1, String(stat))
	var unlucky := _battle([&"ancient_power"], [1, Kit.HIT, 11], [&"splash"], 30, 60)
	assert_eq(Kit.count(unlucky.submit(BattleAction.move(0)), K.STAT_CHANGED), 0)


# --- Ronflement ---------------------------------------------------------------------------------

func test_snore_fails_when_awake() -> void:
	var battle := _battle([&"snore"], [1])
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.FAILED, P))
	assert_null(Kit.find(events, K.DAMAGE, F))


func test_snore_works_while_asleep() -> void:
	var battle := _battle([&"snore"], [1, Kit.HIT, 100], [&"splash"], 30, 60)
	var mine := battle.get_player_side().active.pokemon
	mine.status = StatusRules.SLEEP
	mine.status_turns = 3
	var events := battle.submit(BattleAction.move(0))
	assert_null(Kit.find(events, K.STATUS_PREVENTED, P))
	assert_not_null(Kit.find(events, K.DAMAGE, F))
	assert_eq(mine.status, StatusRules.SLEEP, "il dort toujours")


# --- Voile Miroir -------------------------------------------------------------------------------

func test_mirror_coat_returns_twice_the_special_damage() -> void:
	var battle := _battle([&"mirror_coat"], [1, Kit.HIT, 100, 50], [&"thunder_shock"], 30, 40)
	var events := battle.submit(BattleAction.move(0))
	var received := Kit.find(events, K.DAMAGE, P).amount
	assert_eq(Kit.find(events, K.DAMAGE, F).amount, 2 * received)


func test_mirror_coat_misses_after_a_physical_hit() -> void:
	var battle := _battle([&"mirror_coat"], [1, Kit.HIT], [&"tackle"], 30, 40)
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.MOVE_MISSED, P))
	assert_null(Kit.find(events, K.DAMAGE, F))


# --- Verrouillage, Clairvoyance -----------------------------------------------------------------

func test_lock_on_makes_the_next_move_skip_accuracy() -> void:
	var battle := _battle([&"lock_on", &"tackle"], [1, 1, SURE], [&"splash"], 30, 60)
	var first := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(first, K.LOCKED_ON, P))
	assert_true(_lines(first).contains("Rattata verrouille sa cible !"))
	var second := battle.submit(BattleAction.move(1))
	assert_not_null(Kit.find(second, K.DAMAGE, F))
	assert_eq(_rng.remaining(), 0, "aucun tirage de précision")
	assert_null(battle.get_player_side().active.lock_on_target, "une seule fois")


func test_foresight_lets_normal_moves_hit_a_ghost() -> void:
	var battle := _battle([&"foresight", &"tackle"], [1, 1, Kit.HIT], [&"splash"], 30, 30,
		&"gastly")
	var first := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(first, K.IDENTIFIED, F))
	var second := battle.submit(BattleAction.move(1))
	assert_null(Kit.find(second, K.NO_EFFECT, F))
	assert_not_null(Kit.find(second, K.DAMAGE, F))


func test_a_ghost_without_foresight_ignores_tackle() -> void:
	var battle := _battle([&"tackle"], [1], [&"splash"], 30, 30, &"gastly")
	var events := battle.submit(BattleAction.move(0))
	assert_not_null(Kit.find(events, K.NO_EFFECT, F))


func test_foresight_ignores_raised_evasion() -> void:
	var attacker := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), _types(&"rattata"))
	var defender := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), _types(&"rattata"))
	defender.change_stage(&"eva", 6)
	var tackle := _data.get_move(&"tackle")
	assert_false(DamageCalc.accuracy_check(attacker, defender, tackle,
		Kit.ScriptedRng.new(Kit.draws([50]))), "esquive +6 : seuil 33")
	defender.identified = true
	assert_true(DamageCalc.accuracy_check(attacker, defender, tackle,
		Kit.ScriptedRng.new(Kit.draws([50]))))


# --- IA et Métronome ----------------------------------------------------------------------------

func test_ai_knows_when_the_lot_is_useful() -> void:
	var own := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), _types(&"rattata"))
	var foe := Battler.new(Kit.mon(_data, &"rattata", 30, [&"tackle"]), _types(&"rattata"))
	var mirror := _data.get_move(&"mirror_coat")
	assert_false(BattleAI.status_has_effect(mirror, own, foe))
	own.mirror_damage = 10
	assert_true(BattleAI.status_has_effect(mirror, own, foe))
	var lock := _data.get_move(&"lock_on")
	assert_true(BattleAI.status_has_effect(lock, own, foe))
	own.lock_on_target = foe
	assert_false(BattleAI.status_has_effect(lock, own, foe))
	var foresight := _data.get_move(&"foresight")
	assert_false(BattleAI.status_has_effect(foresight, own, foe), "rien à percer")
	var ghost := Battler.new(Kit.mon(_data, &"gastly", 30, [&"tackle"]), _types(&"gastly"))
	assert_true(BattleAI.status_has_effect(foresight, own, ghost))
	var snore := _data.get_move(&"snore")
	assert_false(BattleAI.damaging_is_sensible(snore, own, foe))
	own.pokemon.status = StatusRules.SLEEP
	assert_true(BattleAI.damaging_is_sensible(snore, own, foe))


func test_metronome_never_calls_rollout() -> void:
	for move: MoveData in MetronomeRules.candidates(_data):
		assert_ne(move.id, &"rollout")
