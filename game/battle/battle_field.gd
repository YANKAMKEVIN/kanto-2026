class_name BattleField
extends RefCounted
## Ce qui vaut pour tout le terrain d'un combat, pas pour un camp ni un Pokémon : la météo
## (attaques de Johto, lot 1 ; `docs/tech/attaques-johto.md`). Classe pure, une par combat
## ([Battle]) ; jamais sauvegardée.
##
## Météo : [member weather] (une de [constant WeatherRules.WEATHERS], ou &"" : temps clair) et
## [member weather_turns], fins de tour restantes (Danse Pluie, Zénith, Tempête de Sable :
## [constant WeatherRules.TURNS], tour du lancer compris, règle moderne [D]).

var weather: StringName = &""
var weather_turns: int = 0


## Vrai si la météo [param id] est en cours (&"" : vrai par temps clair).
func has_weather(id: StringName) -> bool:
	return weather == id


## Pose la météo [param id] pour [param turns] fins de tour (remplace celle d'avant).
func set_weather(id: StringName, turns: int) -> void:
	weather = id
	weather_turns = turns


## Retour au temps clair.
func clear_weather() -> void:
	weather = &""
	weather_turns = 0
