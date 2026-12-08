class_name JohtoMoveRules
extends RefCounted
## Règles pures des attaques de Johto, lot 3a (`docs/tech/attaques-johto.md` §4) : puissance
## variable, Roulade, Baston, Prescience, Pouvoir Antique, Faux-Chage, Clairvoyance. Statique ;
## [Battle] applique, rien ici ne touche au combat. Règles modernes [D], comme les lots 1 et 2.

## Gigotage, Contre : seuils de ⌊48 × PV / PV max⌋ (inclus) et puissance correspondante.
const LOW_HP_STEPS: Array[int] = [1, 4, 9, 16, 32]
const LOW_HP_POWERS: Array[int] = [200, 150, 100, 80, 40]
## Au-dessus du dernier seuil.
const LOW_HP_FLOOR: int = 20
## Roulade : tours d'affilée au plus (puissance doublée à chaque coup qui touche).
const ROLLOUT_TURNS: int = 5
## Poursuite : puissance × 2 contre un Pokémon qui quitte le terrain.
const PURSUIT_FACTOR: int = 2
## Baston : puissance d'un coup = 5 + ⌊Attaque de base de l'équipier / 10⌋.
const BEAT_UP_BASE: int = 5
const BEAT_UP_DIVISOR: int = 10
## Prescience : la vision frappe à la fin du tour N + 2 (N : tour du lancer).
const FUTURE_TURNS: int = 2
## Pouvoir Antique : statistiques montées d'un niveau ensemble.
const OMNIBOOST_STATS: Array[StringName] = [&"atk", &"def", &"spa", &"spd", &"spe"]
## Clairvoyance : types qui touchent de nouveau un Spectre identifié, et le type ainsi exposé.
const FORESIGHT_TYPES: Array[StringName] = [&"normal", &"fighting"]
const GHOST: StringName = &"ghost"

@warning_ignore_start("integer_division")


## Puissance de Gigotage et Contre pour [param hp] PV sur [param max_hp].
static func low_hp_power(hp: int, max_hp: int) -> int:
	var ratio := 48 * hp / maxi(max_hp, 1)
	for i: int in LOW_HP_STEPS.size():
		if ratio <= LOW_HP_STEPS[i]:
			return LOW_HP_POWERS[i]
	return LOW_HP_FLOOR


## Puissance de Roulade au coup [param streak] (0 : premier) : [param base] × 2^streak.
static func rollout_power(base: int, streak: int) -> int:
	return base << clampi(streak, 0, ROLLOUT_TURNS - 1)


## Puissance de chaque coup de Baston : un par Pokémon de [param party] en forme (ni K.O., ni
## œuf, sans statut durable), lanceur compris, dans l'ordre de l'équipe. Vide : la capacité échoue.
static func beat_up_powers(party: Party, data: PokemonData) -> Array[int]:
	var powers: Array[int] = []
	for i: int in party.size():
		var member := party.get_at(i)
		if member == null or member.is_fainted() or member.is_egg() \
				or member.status != StatusRules.NONE:
			continue
		var species := data.get_species(member.species_id)
		var base_attack: int = species.base_stats.get(&"atk", 0) if species != null else 0
		powers.append(BEAT_UP_BASE + base_attack / BEAT_UP_DIVISOR)
	return powers


## Faux-Chage : dégâts bornés pour laisser au moins 1 PV à une cible qui en a [param hp].
static func false_swipe_cap(amount: int, hp: int) -> int:
	return clampi(amount, 0, maxi(hp - 1, 0))


## Types de défense d'un Pokémon contre une attaque de type [param move_type] : sans le type
## Spectre si [param identified] (Clairvoyance) et que l'attaque est Normal ou Combat.
static func defending_types(types: Array[StringName], move_type: StringName,
		identified: bool) -> Array[StringName]:
	if not identified or not FORESIGHT_TYPES.has(move_type) or not types.has(GHOST):
		return types
	var result: Array[StringName] = types.duplicate()
	result.erase(GHOST)
	return result
