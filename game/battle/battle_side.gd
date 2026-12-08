class_name BattleSide
extends RefCounted
## Un camp du combat : équipe, Pokémon en jeu, dresseur, IA (jalon 4 §2.2). Classe pure.

## Nom du dresseur (« Le Rival ») ; vide = Pokémon sauvage (jalon 5).
var trainer_name: String = ""
var party: Party
## Pokémon en jeu (null avant [method Battle.start]).
var active: Battler = null
var is_player: bool = false
## IA du camp ; null pour le joueur (ses choix viennent de la présentation).
var ai: BattleAI = null
## Murs levés sur le camp (Protection, Mur Lumière ; passe systèmes 2) : mur → tours restants.
## Ils restent quand le Pokémon en jeu change.
var screens: Dictionary[StringName, int] = {}
## Prescience (Johto, lot 3a) : vision en route vers ce camp — tour du combat où elle frappe
## (0 : aucune), dégâts déjà calculés et capacité. Elle frappe le Pokémon en jeu à ce moment-là.
var future_turn: int = 0
var future_damage: int = 0
var future_move: StringName = &""


func _init(side_party: Party, player_side: bool, side_trainer: String = "",
		side_ai: BattleAI = null) -> void:
	party = side_party
	is_player = player_side
	trainer_name = side_trainer
	ai = side_ai


## Met en jeu [param pokemon] (niveaux de statistiques remis à zéro).
func send_out(pokemon: Pokemon, data: PokemonData) -> void:
	var species := data.get_species(pokemon.species_id)
	var types: Array[StringName] = species.types if species != null else []
	active = Battler.new(pokemon, types)


## Tours restants du mur [param screen] (0 : pas levé).
func screen_turns(screen: StringName) -> int:
	return int(screens.get(screen, 0))


## Vrai si un mur du camp réduit les dégâts de [param move] (Protection : physiques, Mur
## Lumière : spéciaux).
func is_screened_from(move: MoveData) -> bool:
	match move.category:
		MoveData.Category.PHYSICAL:
			return screen_turns(&"reflect") > 0
		MoveData.Category.SPECIAL:
			return screen_turns(&"light_screen") > 0
	return false


## Vrai s'il reste au camp un Pokémon non K.O.
func has_able() -> bool:
	return party.has_able()


## Vrai si une vision de Prescience est en route vers ce camp.
func has_future_hit() -> bool:
	return future_turn > 0


## Oublie la vision en route (elle a frappé ou s'est perdue).
func clear_future_hit() -> void:
	future_turn = 0
	future_damage = 0
	future_move = &""
