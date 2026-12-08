class_name WeatherRules
extends RefCounted
## Règles de la météo en combat (attaques de Johto, lot 1 : Danse Pluie, Zénith, Tempête de
## Sable ; `docs/tech/attaques-johto.md` §2). Statique et pur. Règles modernes [D] (5e génération
## et suivantes, comme la formule de dégâts de [DamageCalc]) :
## - durée : [constant TURNS] fins de tour, tour du lancer compris ; relancer la même météo
##   échoue, une autre la remplace ;
## - pluie : capacités Eau ×1,5, Feu ×0,5 ; soleil : Feu ×1,5, Eau ×0,5 (avant le critique) ;
## - tempête de sable : en fin de tour, ⅟₁₆ des PV max (au moins 1) aux Pokémon qui ne sont ni
##   Roche, ni Sol, ni Acier ([constant SAND_IMMUNE_TYPES]) ; Défense Spéciale des Pokémon Roche
##   ×1,5 ;
## - par soleil, aucun Pokémon n'est gelé ;
## - capacités liées à la météo, décrites dans les données ([MoveEffect]) : précision imposée
##   (Fatal-Foudre : [constant MoveEffect.Kind.WEATHER_ACCURACY]), soin variable (Synthèse,
##   Aurore, Rayon Lune : HEAL « weather »), charge sautée (Lance-Soleil : CHARGE « instant_in »,
##   puissance ÷ 2 sous une autre météo).

const RAIN: StringName = &"rain"
const SUN: StringName = &"sun"
const SANDSTORM: StringName = &"sandstorm"
const WEATHERS: Array[StringName] = [RAIN, SUN, SANDSTORM]
## Fins de tour d'une météo lancée par une capacité, tour du lancer compris [D].
const TURNS: int = 5
## Part des PV max perdue en fin de tour dans la tempête de sable [D, règle moderne].
const SAND_FRACTION: float = 1.0 / 16.0
const SAND_IMMUNE_TYPES: Array[StringName] = [&"rock", &"ground", &"steel"]
## Défense Spéciale des Pokémon Roche dans la tempête de sable.
const SAND_ROCK_SPD: float = 1.5
## Soin des capacités HEAL « weather » : soleil, autre météo, temps clair (½ des données).
const HEAL_SUN: float = 2.0 / 3.0
const HEAL_OTHER_WEATHER: float = 0.25


static func is_known(weather: StringName) -> bool:
	return WEATHERS.has(weather)


## Multiplicateur des dégâts d'une capacité de type [param move_type] sous [param weather].
static func damage_multiplier(weather: StringName, move_type: StringName) -> float:
	match weather:
		RAIN:
			if move_type == &"water":
				return 1.5
			if move_type == &"fire":
				return 0.5
		SUN:
			if move_type == &"fire":
				return 1.5
			if move_type == &"water":
				return 0.5
	return 1.0


## Multiplicateur de la statistique défensive [param stat] d'un Pokémon de types
## [param types] sous [param weather] (Roche dans la tempête de sable : Défense Spéciale ×1,5).
static func defense_multiplier(weather: StringName, types: Array[StringName],
		stat: StringName) -> float:
	if weather == SANDSTORM and stat == &"spd" and types.has(&"rock"):
		return SAND_ROCK_SPD
	return 1.0


## Vrai si un Pokémon de types [param types] subit la tempête de sable.
static func hurt_by_sand(types: Array[StringName]) -> bool:
	for type: StringName in SAND_IMMUNE_TYPES:
		if types.has(type):
			return false
	return true


## PV perdus dans la tempête de sable par un Pokémon de [param max_hp] PV max (au moins 1).
static func sand_damage(max_hp: int) -> int:
	return maxi(floori(max_hp * SAND_FRACTION), 1)


## Précision de [param move] sous [param weather] : celle d'un effet WEATHER_ACCURACY pour cette
## météo (0 : ne rate jamais), sinon [member MoveData.accuracy].
static func accuracy(move: MoveData, weather: StringName) -> int:
	var effect := move.effect_of(MoveEffect.Kind.WEATHER_ACCURACY)
	if effect != null and effect.weather_accuracy.has(weather):
		return effect.weather_accuracy[weather]
	return move.accuracy


## Part des PV max rendue par l'effet HEAL [param effect] sous [param weather].
static func heal_fraction(effect: MoveEffect, weather: StringName) -> float:
	if not effect.weather_heal or weather == &"":
		return effect.fraction
	return HEAL_SUN if weather == SUN else HEAL_OTHER_WEATHER


## Vrai si la capacité à charge [param move] frappe tout de suite sous [param weather]
## (Lance-Soleil au soleil).
static func skips_charge(move: MoveData, weather: StringName) -> bool:
	var charge := move.charge_effect()
	return charge != null and weather != &"" and charge.instant_in == weather


## Multiplicateur de puissance de [param move] sous [param weather] : une capacité à charge qui
## frappe tout de suite sous une météo ([member MoveEffect.instant_in]) est affaiblie (÷ 2) sous
## toute autre météo (Lance-Soleil sous la pluie ou dans le sable).
static func power_multiplier(move: MoveData, weather: StringName) -> float:
	var charge := move.charge_effect()
	if charge == null or charge.instant_in == &"" or weather == &"" \
			or weather == charge.instant_in:
		return 1.0
	return 0.5


## Vrai si [param weather] empêche le gel (soleil).
static func prevents_freeze(weather: StringName) -> bool:
	return weather == SUN
