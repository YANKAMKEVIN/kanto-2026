class_name Battler
extends RefCounted
## Le Pokémon en jeu d'un camp : le [Pokemon] et ses niveaux de statistiques du combat
## (jalon 4 §2.2). Classe pure.
##
## Niveaux −6..+6 pour [constant MoveEffect.STAGE_STATS] ; « acc » et « eva » existent mais
## aucune capacité du jalon ne les modifie. Multiplicateurs modernes : max(2, 2+s)/max(2, 2−s)
## pour les statistiques, max(3, 3+s)/max(3, 3−s) pour la précision.

const STAGE_MIN: int = -6
const STAGE_MAX: int = 6

var pokemon: Pokemon
## Types de l'espèce (copiés à l'envoi : bonus de type, efficacité).
var types: Array[StringName] = []
## Vampigraine (jalon 5 Q28) : fraction des PV max drainée à chaque fin de tour, 0 = pas de
## graine. Statut volatil : il disparaît quand le Pokémon quitte le terrain (un nouveau
## Battler est créé à chaque envoi).
var seed_fraction: float = 0.0
## Confusion (jalon 11, dossier 14 §3.2) : tentatives d'agir encore confuses (1 à 4 à
## l'application) ; 0 = pas confus. Perdue au changement de Pokémon et à la fin du combat
## (un nouveau Battler à chaque envoi ; jamais sauvegardée).
var confusion_turns: int = 0
## Apeuré ce tour-ci (jalon 11) : il ne pourra pas agir ; remis à faux en fin de tour.
var flinched: bool = false
## Puissance (jalon 11) : critique +2 niveaux tant que le Pokémon reste en jeu.
var focused: bool = false
## Patience (jalon 11, CT34, dossier 14 §6.3) : tour de Patience déjà joué (0 = pas de Patience,
## 1 = s'est préparé, 2 = a encaissé ; la riposte vient au tour suivant), emplacement de la
## capacité (action imposée) et dégâts directs reçus depuis la préparation. Perdu au changement,
## au K.O. et à la fin du combat (jamais sauvegardé).
var bide_stage: int = 0
var bide_slot: int = -1
var bide_stock: int = 0
## Piège (jalon 12, Ligotage, Étreinte, Danse Flamme) : fins de tour encore à subir (0 = libre),
## capacité qui le retient (phrases par capacité), part des PV max perdue par tour, et le
## [Battler] lanceur : le piège finit quand il quitte le terrain. Perdu au changement, au K.O. et
## à la fin du combat (jamais sauvegardé).
var trap_turns: int = 0
var trap_move: StringName = &""
var trap_fraction: float = 0.0
var trap_source: Battler = null
## Entrave (jalon 12) : emplacement de la dernière capacité lancée (posé à MOVE_USED ; −1 = aucune
## encore, ou Lutte), emplacement bloqué (−1 = aucun) et fins de tour restantes.
var last_move_slot: int = -1
var disabled_slot: int = -1
var disabled_turns: int = 0
## « Charge puis frappe » (jalon 14, Tunnel, `jalon-14.md` §2.3) : emplacement de la capacité
## chargée (−1 = aucune charge ; au tour suivant, action imposée) et invulnérabilité pendant la
## charge (sous terre). Perdu au changement, au K.O. et à la fin du combat (jamais sauvegardé).
var charge_slot: int = -1
var invulnerable: bool = false
## Ultralaser (jalon 19) : emplacement de la capacité qui impose le repos au tour suivant (−1 =
## aucun repos). Action imposée comme une charge ; perdu au changement, au K.O. et à la fin du
## combat (un nouveau Battler à chaque envoi ; jamais sauvegardé).
var recharge_slot: int = -1
## Jalon 23 (T18) : poison grave de Toxik ([ToxicRules]) : vrai si le statut POISON du Pokémon est
## grave, et compteur N (dégâts N/16 en fin de tour). Perdus au changement et à la fin du combat
## (un nouveau Battler à chaque envoi ; jamais sauvegardés) : le Pokémon garde un poison simple.
var toxic: bool = false
var toxic_counter: int = ToxicRules.OFF
## Riposte (jalon 27, Rouge/Bleu) : dégâts du dernier coup reçu de la capacité adverse la plus
## récente, si elle est de type Normal ou Combat (Lutte comprise) ; 0 sinon (aucun coup, autre
## type, capacité sans dégâts, Riposte). Remis à 0 chaque fois que l'adversaire lance une
## capacité. Perdu au changement (un nouveau Battler à chaque envoi ; jamais sauvegardé).
var counter_damage: int = 0
## Jalon 30 (Q30-3, capacités de la Ligue ; jamais sauvegardé, perdu au changement et au K.O.) :
## Frénésie en cours (chaque coup direct reçu monte l'Attaque ; finit dès qu'il lance autre chose),
## Mania / Danse Fleur (emplacement imposé et tours restants après celui-ci ; −1 = aucune),
## et dernière capacité lancée (Mimique de l'adversaire ; &"" = aucune).
var raging: bool = false
var rampage_slot: int = -1
var rampage_turns: int = 0
## Mania finie à ce tour : confusion de fatigue en fin de tour ([Battle]).
var rampage_tired: bool = false
var last_move_id: StringName = &""
## Attaques de Johto, lot 2 ([GuardRules] ; jamais sauvegardé, perdu au changement) : PV du clone
## (0 = pas de clone), Ténacité active ce tour-ci, et réussites de Ténacité d'affilée.
var substitute_hp: int = 0
var enduring: bool = false
var endure_chain: int = 0
## Attaques de Johto, lot 3a ([JohtoMoveRules] ; jamais sauvegardé, perdu au changement) :
## dégâts du dernier coup spécial reçu (Voile Miroir, remis à 0 comme [member counter_damage]),
## Roulade en cours (emplacement imposé, −1 = aucune ; coups déjà portés), cible verrouillée
## (Verrouillage : la prochaine capacité contre elle touche), et Clairvoyance subie.
var mirror_damage: int = 0
var rollout_slot: int = -1
var rollout_streak: int = 0
var lock_on_target: Battler = null
var identified: bool = false
## Capacités jouées en combat : celles du Pokémon (même tableau : les PP dépensés sont les
## siens), ou, après Morphing (Johto, lot 3b), des copies à [constant JohtoStateRules.TRANSFORM_PP]
## PP qui disparaissent avec le [Battler]. Lire les capacités du combat ici, jamais dans
## [member Pokemon.moves].
var moves: Array[MoveSlot] = []
## Attaques de Johto, lot 3b ([JohtoStateRules] ; jamais sauvegardé, perdu au changement sauf
## Relais) : Morphing (espèce imitée, &"" = aucune ; statistiques copiées, PV exclus), Regard Noir
## (le [Battler] qui retient ce Pokémon), compte de Requiem (0 = aucun), Malédiction, Encore
## (emplacement imposé, −1 = aucun ; fins de tour restantes) et Lien du Destin.
var transformed_into: StringName = &""
var stat_override: Dictionary[StringName, int] = {}
var escape_source: Battler = null
var perish_count: int = 0
var cursed: bool = false
var encore_slot: int = -1
var encore_turns: int = 0
var destiny_bond: bool = false
var _stages: Dictionary[StringName, int] = {}

@warning_ignore_start("integer_division")


func _init(in_battle: Pokemon, species_types: Array[StringName]) -> void:
	pokemon = in_battle
	moves = in_battle.moves
	types = species_types.duplicate()
	reset_stages()


## Niveau actuel de [param stat] (0 si la statistique n'a pas de niveau).
func get_stage(stat: StringName) -> int:
	return _stages.get(stat, 0)


## Applique [param delta] au niveau de [param stat], borné à −6..+6. Renvoie la variation
## réellement appliquée (0 si déjà au bout).
func change_stage(stat: StringName, delta: int) -> int:
	if not _stages.has(stat):
		push_error("Battler : statistique sans niveau « %s »" % stat)
		return 0
	var before: int = _stages[stat]
	_stages[stat] = clampi(before + delta, STAGE_MIN, STAGE_MAX)
	return _stages[stat] - before


func reset_stages() -> void:
	for stat: StringName in MoveEffect.STAGE_STATS:
		_stages[stat] = 0


## Statistique [param stat] en combat, niveau compris. Un coup critique ignore les baisses
## de l'attaquant ([param ignore_drops]) et les hausses du défenseur ([param ignore_boosts]).
func effective_stat(stat: StringName, ignore_drops: bool = false,
		ignore_boosts: bool = false) -> int:
	var stage := get_stage(stat)
	if (ignore_drops and stage < 0) or (ignore_boosts and stage > 0):
		stage = 0
	var base: int = stat_override.get(stat, pokemon.stats.get(stat, 0))
	return base * maxi(2, 2 + stage) / maxi(2, 2 - stage)


## Vrai si le Pokémon est en pleine Patience (son action est imposée).
func is_biding() -> bool:
	return bide_stage > 0


## Oublie la Patience en cours (riposte, rupture).
func clear_bide() -> void:
	bide_stage = 0
	bide_slot = -1
	bide_stock = 0


## Vrai si le Pokémon a chargé une capacité qui frappera au tour suivant (jalon 14).
func is_charging() -> bool:
	return charge_slot >= 0


## Oublie la charge en cours (frappe, interruption, K.O.).
func clear_charge() -> void:
	charge_slot = -1
	invulnerable = false


## Vrai si l'action du Pokémon est imposée (Patience, charge du jalon 14, repos d'Ultralaser du
## jalon 19) : [method locked_slot] donne la capacité à soumettre.
func is_action_locked() -> bool:
	return is_biding() or is_charging() or is_recharging() or is_rampaging() or is_rolling()


## Emplacement de la capacité imposée ([method is_action_locked]), ou −1.
func locked_slot() -> int:
	if is_biding():
		return bide_slot
	if is_recharging():
		return recharge_slot
	if is_rampaging():
		return rampage_slot
	if is_rolling():
		return rollout_slot
	return charge_slot


## Vrai si le Pokémon ne peut pas quitter le terrain de lui-même : tour forcé de Patience
## (jalon 11) ou de charge (jalon 14, [method is_charging]), ou piège (Ligotage, Claquoir…
## jalon 12, [method is_trapped]). Lu par l'IA qui change de Pokémon ([AiSwitchRule], jalon 13).
func is_locked() -> bool:
	return is_action_locked() or is_trapped() or escape_source != null


## Vrai si un clone (Clonage) protège le Pokémon.
func has_substitute() -> bool:
	return substitute_hp > 0


## Vrai si le Pokémon est confus.
func is_confused() -> bool:
	return confusion_turns > 0


## Vrai si une graine de Vampigraine est plantée sur ce Pokémon.
func is_seeded() -> bool:
	return seed_fraction > 0.0


## Vrai si le Pokémon a l'un des types de [param type_ids].
func has_any_type(type_ids: Array[StringName]) -> bool:
	for type: StringName in type_ids:
		if types.has(type):
			return true
	return false


## Indices des capacités qui ont encore des PP, sauf celle que bloque une Entrave (jalon 12) ;
## vide = Lutte.
func usable_moves() -> Array[int]:
	var result: Array[int] = []
	# Encore (Johto, lot 3b) : seule la capacité imposée reste, tant qu'elle a des PP.
	if is_encored():
		if encore_slot < moves.size() and moves[encore_slot].pp > 0 \
				and encore_slot != disabled_slot:
			result.append(encore_slot)
		return result
	for i: int in moves.size():
		if moves[i].pp > 0 and i != disabled_slot:
			result.append(i)
	return result


## Multiplicateur d'un niveau de statistique (−6 → 0,25 ; +6 → 4).
static func stage_multiplier(stage: int) -> float:
	return float(maxi(2, 2 + stage)) / float(maxi(2, 2 - stage))


## Multiplicateur de précision pour un niveau net (précision − esquive).
static func accuracy_multiplier(stage: int) -> float:
	var net := clampi(stage, STAGE_MIN, STAGE_MAX)
	return float(maxi(3, 3 + net)) / float(maxi(3, 3 - net))


## Vrai si le Pokémon est piégé (Ligotage…) : ni fuite ni changement (jalon 12).
func is_trapped() -> bool:
	return trap_turns > 0


## Libère le Pokémon de son piège.
func clear_trap() -> void:
	trap_turns = 0
	trap_move = &""
	trap_fraction = 0.0
	trap_source = null


## Vrai si une capacité du Pokémon est bloquée par une Entrave (jalon 12).
func has_disabled_move() -> bool:
	return disabled_slot >= 0


## Lève l'Entrave.
func clear_disable() -> void:
	disabled_slot = -1
	disabled_turns = 0


## Vrai si le Pokémon doit se reposer ce tour-ci (Ultralaser, jalon 19).
func is_recharging() -> bool:
	return recharge_slot >= 0


## Vrai si le Pokémon est pris dans sa Mania ou sa Danse Fleur (jalon 30) : action imposée.
func is_rampaging() -> bool:
	return rampage_slot >= 0


## Oublie la Mania en cours.
func clear_rampage() -> void:
	rampage_slot = -1
	rampage_turns = 0


## Vrai si le Pokémon roule (Roulade, Johto lot 3a) : action imposée.
func is_rolling() -> bool:
	return rollout_slot >= 0


## Arrête la Roulade en cours.
func clear_rollout() -> void:
	rollout_slot = -1
	rollout_streak = 0


## Types de défense contre une attaque de type [param move_type] (Clairvoyance,
## [method JohtoMoveRules.defending_types]).
func types_against(move_type: StringName) -> Array[StringName]:
	return JohtoMoveRules.defending_types(types, move_type, identified)


## Vrai si Encore impose une capacité (Johto, lot 3b).
func is_encored() -> bool:
	return encore_slot >= 0


## Lève Encore.
func clear_encore() -> void:
	encore_slot = -1
	encore_turns = 0


## Vrai si le Pokémon a pris l'apparence d'un autre (Morphing).
func is_transformed() -> bool:
	return transformed_into != &""


## Morphing : le Pokémon prend l'espèce [param species], les types, les statistiques (sauf les
## PV), les niveaux et les capacités de [param model] (copies à
## [constant JohtoStateRules.TRANSFORM_PP] PP au plus). [member Pokemon.moves] ne change pas.
func transform_into(model: Battler, species: StringName) -> void:
	transformed_into = species
	types = model.types.duplicate()
	stat_override.clear()
	for stat: StringName in model.pokemon.stats:
		if stat != &"hp":
			stat_override[stat] = model.stat_override.get(stat, model.pokemon.stats[stat])
	copy_stages_from(model)
	var copies: Array[MoveSlot] = []
	for slot: MoveSlot in model.moves:
		var pp := mini(slot.max_pp, JohtoStateRules.TRANSFORM_PP)
		copies.append(MoveSlot.new(slot.move_id, pp))
	moves = copies


## Boost, Morphing : les niveaux de statistiques de [param other], tous.
func copy_stages_from(other: Battler) -> void:
	for stat: StringName in MoveEffect.STAGE_STATS:
		_stages[stat] = other.get_stage(stat)


## Relais (Johto, lot 3b) : ce Pokémon qui entre reprend de [param old] les niveaux, la
## confusion, Puissance, la graine, le clone, le compte de Requiem, la Malédiction et Regard Noir.
func inherit_baton(old: Battler) -> void:
	copy_stages_from(old)
	confusion_turns = old.confusion_turns
	focused = old.focused
	seed_fraction = old.seed_fraction
	substitute_hp = old.substitute_hp
	perish_count = old.perish_count
	cursed = old.cursed
	escape_source = old.escape_source
