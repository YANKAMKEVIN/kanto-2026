class_name DamageCalc
extends RefCounted
## Précision et dégâts, formule moderne (5e génération et suivantes), jalon 4 §2.2.
## Statique et pur ; tout l'aléatoire vient du [GameRng] reçu.
##
## Ordre des tirages de [method compute] : aucun si la cible est immunisée ; précision
## (roll(100), sauf capacité qui ne rate jamais, ou coup suivant d'une capacité à plusieurs
## coups : [param check_accuracy] faux) ; critique (roll(24), roll(8)… selon
## [member MoveData.crit_stage]) ; aléatoire (85..100, un roll(16)).
## Dégâts : base = ⌊⌊⌊2·N/5 + 2⌋ · P · A / D⌋ / 50⌋ + 2, puis dans l'ordre critique ×1,5,
## aléatoire ⌊× (85..100) / 100⌋, bonus de type (STAB) ×1,5, efficacité ; chaque étape
## arrondie vers le bas, minimum 1 si l'efficacité n'est pas nulle. Physique : Attaque /
## Défense ; spéciale : Attaque Spéciale / Défense Spéciale. Un critique ignore les baisses
## de l'attaquant et les hausses du défenseur. Un attaquant brûlé inflige moitié moins de dégâts
## physiques (jalon 11, après l'efficacité, au moins 1).
## Météo (attaques de Johto, lot 1, [WeatherRules]) : [param weather] multiplie les dégâts Eau et
## Feu juste après la base (avant le critique, arrondi vers le bas), la Défense Spéciale des
## Pokémon Roche dans le sable, la puissance de Lance-Soleil hors du soleil, et peut imposer la
## précision (Fatal-Foudre). &"" : temps clair, rien ne change.
## Clairvoyance (lot 3a) : Normal et Combat touchent un Spectre identifié, dont l'esquive gagnée
## ne compte plus ([method Battler.types_against]).

## Puissance de l'attaque qu'un Pokémon confus s'inflige (jalon 11, dossier 14 §3.2).
const CONFUSION_POWER: int = 40

@warning_ignore_start("integer_division")


## Résultat d'une capacité offensive de [param attacker] sur [param defender].
static func compute(attacker: Battler, defender: Battler, move: MoveData, chart: TypeChart,
		rng: GameRng, check_accuracy: bool = true, weather: StringName = &"") -> DamageResult:
	var result := DamageResult.new()
	var attack_type := &"" if move.typeless else move.type
	result.effectiveness = chart.multiplier(attack_type, defender.types_against(attack_type))
	if result.effectiveness == 0.0:
		result.hit = true
		return result
	if check_accuracy and not accuracy_check(attacker, defender, move, rng, weather):
		return result
	result.hit = true
	result.critical = rng.chance(1, crit_denominator(attacker, move))
	var physical := move.category == MoveData.Category.PHYSICAL
	var attack := attacker.effective_stat(&"atk" if physical else &"spa", result.critical)
	var defense_stat := &"def" if physical else &"spd"
	var defense := floori(defender.effective_stat(defense_stat, false, result.critical)
		* WeatherRules.defense_multiplier(weather, defender.types, defense_stat))
	var level := attacker.pokemon.level
	var power := maxi(floori(move.power * WeatherRules.power_multiplier(move, weather)), 1)
	var damage := (2 * level / 5 + 2) * power * attack / maxi(defense, 1) / 50 + 2
	if not move.typeless:
		damage = floori(damage * WeatherRules.damage_multiplier(weather, move.type))
	if result.critical:
		damage = damage * 3 / 2
	damage = damage * rng.range_int(85, 100) / 100
	if not move.typeless and attacker.types.has(move.type):
		damage = damage * 3 / 2
	damage = floori(damage * result.effectiveness)
	# Brûlure (jalon 11, [StatusRules]) : dégâts physiques du lanceur brûlé ÷ 2.
	if physical and StatusRules.halves_physical(attacker.pokemon.status):
		damage = damage / 2
	result.amount = maxi(damage, 1)
	return result


## Dénominateur de la chance de critique de [param move] lancée par [param attacker] :
## niveau de la capacité, +2 avec Puissance (jalon 11).
static func crit_denominator(attacker: Battler, move: MoveData) -> int:
	var stage := move.crit_stage + (2 if attacker.focused else 0)
	return MoveData.CRIT_DENOMINATORS[clampi(stage, 0, MoveData.CRIT_DENOMINATORS.size() - 1)]


## Dégâts que [param battler] s'inflige dans sa confusion (jalon 11) : attaque physique sans
## type ni critique de puissance [constant CONFUSION_POWER], son Attaque contre sa Défense,
## facteur aléatoire (un roll(16)) ; au moins 1.
static func confusion_damage(battler: Battler, rng: GameRng) -> int:
	var attack := battler.effective_stat(&"atk")
	var defense := battler.effective_stat(&"def")
	var level := battler.pokemon.level
	var damage := (2 * level / 5 + 2) * CONFUSION_POWER * attack / maxi(defense, 1) / 50 + 2
	damage = damage * rng.range_int(85, 100) / 100
	return maxi(damage, 1)


## Vrai si la capacité touche : toujours si sa précision vaut 0 (aucun tirage), sinon
## roll(100) ≤ précision × multiplicateur (précision du lanceur − esquive de la cible). La
## précision est [member MoveData.accuracy], ou celle que la météo [param weather] impose
## ([method WeatherRules.accuracy]).
static func accuracy_check(attacker: Battler, defender: Battler, move: MoveData,
		rng: GameRng, weather: StringName = &"") -> bool:
	var accuracy := WeatherRules.accuracy(move, weather)
	if accuracy == 0:
		return true
	var evasion := defender.get_stage(&"eva")
	# Clairvoyance (Johto, lot 3a) : l'esquive gagnée par la cible ne compte plus.
	if defender.identified:
		evasion = mini(evasion, 0)
	var net := attacker.get_stage(&"acc") - evasion
	var threshold := floori(accuracy * Battler.accuracy_multiplier(net))
	return rng.roll(100) <= threshold
