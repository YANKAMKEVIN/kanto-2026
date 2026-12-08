class_name GuardRules
extends RefCounted
## Règles des capacités de protection (attaques de Johto, lot 2 : Clonage, Ténacité, Rune
## Protect ; `docs/tech/attaques-johto.md` §3). Statique et pur. Règles modernes [D] :
## - Clonage : le lanceur perd ¼ de ses PV max (arrondi vers le bas, au moins 1), que le clone
##   reçoit ; échoue s'il a déjà un clone ou pas plus de PV que ce prix. Le clone encaisse les
##   dégâts directs des capacités adverses et arrête leurs effets sur la cible
##   ([method substitute_blocks]) ; une capacité de statut adverse qui ne porte que de tels
##   effets échoue. Il disparaît à 0 PV ou quand le Pokémon quitte le terrain ;
## - Ténacité (priorité +4 dans les données) : jusqu'à la fin du tour, un coup fatal laisse 1 PV ;
##   relancée d'affilée, la n-ième réussit une fois sur 3ⁿ⁻¹ ;
## - Rune Protect : un mur ([constant SAFEGUARD], 5 tours, [constant MoveEffect.SCREEN_TURNS])
##   qui protège le camp des statuts durables et de la confusion infligés par l'adversaire.

## Identifiant du mur de Rune Protect (aussi celui de la capacité).
const SAFEGUARD: StringName = &"safeguard"
## Part des PV max sacrifiée pour le clone.
const SUBSTITUTE_COST: float = 0.25
## Ténacité : dénominateur de la chance par réussite précédente d'affilée (1 sur 3, 9, 27…).
const ENDURE_ODDS: int = 3
## Borne de la série (1 sur 729 au-delà).
const ENDURE_MAX_CHAIN: int = 6
## Effets d'une capacité adverse arrêtés par un clone (STAT_STAGE : sur la cible seulement).
const SUBSTITUTE_BLOCKED: Array[MoveEffect.Kind] = [MoveEffect.Kind.STATUS,
	MoveEffect.Kind.CONFUSION, MoveEffect.Kind.SEED, MoveEffect.Kind.FLINCH,
	MoveEffect.Kind.TRAP, MoveEffect.Kind.DISABLE]


## PV que coûte un clone à un Pokémon de [param max_hp] PV max.
static func substitute_cost(max_hp: int) -> int:
	return maxi(floori(max_hp * SUBSTITUTE_COST), 1)


## Vrai si un clone arrête [param effect] d'une capacité adverse.
static func substitute_blocks(effect: MoveEffect) -> bool:
	if effect.kind == MoveEffect.Kind.STAT_STAGE:
		return effect.target == MoveEffect.Target.FOE
	return SUBSTITUTE_BLOCKED.has(effect.kind)


## Vrai si la capacité de statut [param move] échoue contre un clone : tous ses effets sont
## arrêtés (au moins un).
static func substitute_blocks_move(move: MoveData) -> bool:
	if move.is_damaging() or move.effects.is_empty():
		return false
	for effect: MoveEffect in move.effects:
		if not substitute_blocks(effect):
			return false
	return true


## Ténacité réussit-elle après [param chain] réussites d'affilée ? La première, toujours (aucun
## tirage) ; ensuite un tirage chance(1, 3^chain).
static func endure_holds(chain: int, rng: GameRng) -> bool:
	if chain <= 0:
		return true
	return rng.chance(1, ENDURE_ODDS ** mini(chain, ENDURE_MAX_CHAIN))
