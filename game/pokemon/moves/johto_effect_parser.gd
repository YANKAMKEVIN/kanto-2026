class_name JohtoEffectParser
extends RefCounted
## Lecture des sortes d'effets ajoutées pour les attaques de Johto
## (`docs/tech/attaques-johto.md`) : [PokemonData] lui confie ces sortes. Statique et pur ;
## renvoie les erreurs (vide : effet valide), que [PokemonData] signale.

## Clés admises par sorte (« kind » compris) ; [constant _OPTIONAL] : clés facultatives.
const KEYS: Dictionary[MoveEffect.Kind, Array] = {
	MoveEffect.Kind.WEATHER: ["kind", "weather"],
	MoveEffect.Kind.WEATHER_ACCURACY: ["kind", "rain", "sun", "sandstorm"],
	MoveEffect.Kind.SUBSTITUTE: ["kind"],
	MoveEffect.Kind.ENDURE: ["kind"],
}
const _OPTIONAL: Array[String] = ["rain", "sun", "sandstorm"]


## Vrai si la sorte [param kind] est lue ici.
static func handles(kind: MoveEffect.Kind) -> bool:
	return KEYS.has(kind)


## Remplit [param effect] (sa sorte déjà posée) depuis [param entry]. Erreurs, préfixées de
## [param where].
static func parse(entry: Dictionary, effect: MoveEffect, where: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var allowed: Array = KEYS[effect.kind]
	for key: Variant in entry:
		if not allowed.has(str(key)):
			errors.append("%s : clé inconnue « %s »" % [where, key])
	for key: Variant in allowed:
		if not _OPTIONAL.has(key) and not entry.has(key):
			errors.append("%s : « %s » est obligatoire" % [where, key])
	match effect.kind:
		MoveEffect.Kind.WEATHER:
			var weather: Variant = entry.get("weather")
			if not weather is String or not WeatherRules.is_known(StringName(weather)):
				errors.append("%s : « weather » vaut %s" % [where,
					", ".join(PackedStringArray(WeatherRules.WEATHERS))])
			else:
				effect.weather = StringName(weather)
		MoveEffect.Kind.WEATHER_ACCURACY:
			for weather: StringName in WeatherRules.WEATHERS:
				if not entry.has(String(weather)):
					continue
				var value: Variant = entry[String(weather)]
				if not _is_int(value) or int(value) < 0 or int(value) > 100:
					errors.append("%s : « %s » : précision de 0 à 100 attendue" % [where, weather])
				else:
					effect.weather_accuracy[weather] = int(value)
			if effect.weather_accuracy.is_empty() and errors.is_empty():
				errors.append("%s : au moins une météo (%s)" % [where,
					", ".join(PackedStringArray(WeatherRules.WEATHERS))])
	return errors


static func _is_int(value: Variant) -> bool:
	return value is int or (value is float and is_equal_approx(value, roundf(value)))
