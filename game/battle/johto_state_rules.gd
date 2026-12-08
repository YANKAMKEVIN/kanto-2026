class_name JohtoStateRules
extends RefCounted
## Règles pures des attaques de Johto, lot 3b (`docs/tech/attaques-johto.md` §5) : Morphing,
## Conversion 1 et 2, Requiem, Malédiction, Encore, Glas de Soin. Statique ; [Battle] applique.
## Règles modernes [D], comme les lots précédents.

## Requiem : fins de tour avant le K.O. (le compte affiché descend 2, 1, 0).
const PERISH_COUNT: int = 3
## Encore : fins de tour où la capacité est imposée.
const ENCORE_TURNS: int = 3
## Morphing : PP de chaque capacité copiée.
const TRANSFORM_PP: int = 5
## Malédiction d'un Spectre : part des PV max payée par le lanceur, puis perdue par la cible à
## chaque fin de tour.
const CURSE_COST: float = 0.5
const CURSE_FRACTION: float = 0.25
## Malédiction d'un autre type : Vitesse −1, Attaque +1, Défense +1.
const CURSE_STAGES: Dictionary[StringName, int] = {&"spe": -1, &"atk": 1, &"def": 1}
## Encore échoue sur ces sortes de capacités (et sur Lutte).
const ENCORE_REFUSED: Array[MoveEffect.Kind] = [MoveEffect.Kind.ENCORE,
	MoveEffect.Kind.TRANSFORM, MoveEffect.Kind.MIRROR, MoveEffect.Kind.METRONOME]
## Brume : mur qui arrête les baisses de statistiques venues d'en face.
const MIST: StringName = &"mist"
const GHOST: StringName = &"ghost"


## PV payés par un Spectre qui lance Malédiction (au moins 1).
static func curse_cost(max_hp: int) -> int:
	return maxi(floori(max_hp * CURSE_COST), 1)


## PV perdus en fin de tour par un Pokémon maudit (au moins 1).
static func curse_damage(max_hp: int) -> int:
	return maxi(floori(max_hp * CURSE_FRACTION), 1)


## Vrai si Encore peut imposer [param move] (null : aucune capacité encore lancée).
static func encore_allows(move: MoveData) -> bool:
	if move == null or move.id == &"struggle":
		return false
	for kind: MoveEffect.Kind in ENCORE_REFUSED:
		if move.effect_of(kind) != null:
			return false
	return true


## Conversion 2 : types que le lanceur peut prendre contre une attaque de type [param move_type]
## (ceux qui la résistent ou l'ignorent, sauf ceux qu'il a déjà), dans l'ordre de la table.
static func conversion_2_types(chart: TypeChart, move_type: StringName,
		own_types: Array[StringName]) -> Array[StringName]:
	var result: Array[StringName] = []
	for type: StringName in chart.get_type_ids():
		if own_types.has(type):
			continue
		if chart.single(move_type, type) < 1.0:
			result.append(type)
	return result


## Glas de Soin : Pokémon de [param party] dont le statut durable est à soigner (ni K.O., ni œuf).
static func bell_patients(party: Party) -> Array[Pokemon]:
	var result: Array[Pokemon] = []
	for i: int in party.size():
		var member := party.get_at(i)
		if member != null and not member.is_fainted() and not member.is_egg() \
				and member.status != StatusRules.NONE:
			result.append(member)
	return result
