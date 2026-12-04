class_name MenuArt
extends RefCounted
## Images peintes du Menu Dresseur (MM.1, docs/tech/menu-maquettes.md) : **seul** endroit qui
## connaît leurs chemins. Les fichiers sont préparés par `tools/art/preparer_menu.py` (noms
## stables) ; les Pokémon restent les artworks officiels de [PokedexArt].
## - Illustration d'une carte du tableau de bord : [method card_illustration] (par écran).
## - Portrait peint du héros en buste : [method hero_bust].
## - Icône peinte d'un objet : [method item_icon] (null si l'objet n'en a pas encore). Les CT
##   (hors CS) partagent un disque peint par **type** de la capacité enseignée (RP-256, [D] du
##   2026-11-02 : `tm_<type>.webp`), table posée par Boot ([method set_tm_types]).
## - Pokémon : [method pokemon_thumbnail] (vignette 128 de l'atlas) et [method pokemon_portrait]
##   (grand artwork resserré), par numéro du Pokédex ; null pour 0 (numéro inconnu). Un œuf
##   (JOH0) : [method egg], par [method member_thumbnail] et [method member_portrait].
## - Badge peint (chantier « Menu Dresseur peint », 2026-11-01) : [method badge_icon] par identifiant
##   de `data/badges.json`, [method badge_unknown] pour le gabarit neutre d'un badge non obtenu ;
##   null si l'image manque (l'écran garde alors l'emblème SVG teinté).
## - Aperçu d'une zone (MM.2) : [method zone_preview], capture floutée de sa carte peinte
##   (`tools/build_zone_previews.gd`) ; null si la zone n'en a pas (l'écran recadre alors
##   l'illustration de Kanto : [method zone_crop]).
## Chargées à la demande, puis gardées (une seule copie partagée par tous les écrans).

const CARD_DIR := "res://assets/ui/menu/cards/"
const HERO_BUST_PATH := "res://assets/ui/menu/hero_bust.webp"
const EGG_PATH := "res://assets/ui/menu/egg.webp"
const ITEM_DIR := "res://assets/ui/items/"
const ZONE_DIR := "res://assets/ui/map/zones/"
const BADGE_DIR := "res://assets/ui/badges/"
## Gabarit neutre du badge non obtenu (le même pour les huit emplacements, dossier 08 §6).
const BADGE_UNKNOWN_ID := &"unknown"
## Rapport des aperçus de zones (et des recadrages de l'illustration qui les remplacent).
const ZONE_ASPECT := 16.0 / 9.0
## Un recadrage de l'illustration couvre au moins ce côté (pixels de l'image) autour de la zone.
const ZONE_CROP_MIN_HEIGHT := 220.0
const EXTENSION := ".webp"
## Disque de CT d'un type : « tm_<type>.webp ».
const TM_DISC_PREFIX := "tm_"

static var _cache: Dictionary[String, Texture2D] = {}
## Type de la capacité enseignée par chaque CT (hors CS) : identifiant de l'objet → type.
static var _tm_types: Dictionary[StringName, StringName] = {}


## « res://assets/ui/menu/cards/team.webp » pour [param screen] ([constant MenuRoute.TEAM]…).
static func card_path(screen: StringName) -> String:
	return CARD_DIR + String(screen) + EXTENSION


## Illustration de la carte de [param screen] ; null si elle n'existe pas.
static func card_illustration(screen: StringName) -> Texture2D:
	return _load(card_path(screen))


## Apparence du joueur pour le buste (chantier JR) : posée par [MenuDirector] à l'ouverture du
## menu (l'UI ne lit pas l'état de la partie).
static var player_look: StringName = &"hero"
## Costume porté (dossier-costumes.md, CO-5) : posé avec [member player_look] ; &"" = tenue
## d'origine.
static var player_costume: StringName = &""


## Buste du joueur selon [member player_look] (héros ou joueuse, [TrainerLooks]).
static func hero_bust() -> Texture2D:
	return bust_for(player_look, player_costume)


static func bust_for(look: StringName, costume: StringName = &"") -> Texture2D:
	return _load(TrainerLooks.bust_path(look, costume))


## Chemin de l'icône de [param item_id] ; une CT dont le type est connu prend le disque de son
## type ([method set_tm_types]).
static func item_icon_path(item_id: StringName) -> String:
	if _tm_types.has(item_id):
		return tm_disc_path(_tm_types[item_id])
	return ITEM_DIR + String(item_id) + EXTENSION


## « res://assets/ui/items/tm_fire.webp » pour [param type].
static func tm_disc_path(type: StringName) -> String:
	return ITEM_DIR + TM_DISC_PREFIX + String(type) + EXTENSION


## Pose la table CT → type (Boot, une fois les objets et les capacités chargés, table de la bibliothèque des objets).
static func set_tm_types(types: Dictionary[StringName, StringName]) -> void:
	_tm_types = types


## Icône peinte de [param item_id] ; null si l'objet n'en a pas (l'écran garde son icône).
static func item_icon(item_id: StringName) -> Texture2D:
	return _load(item_icon_path(item_id))


static func badge_icon_path(badge_id: StringName) -> String:
	return BADGE_DIR + String(badge_id) + EXTENSION


## Badge peint [param badge_id] ; null si l'identifiant est vide ou l'image absente.
static func badge_icon(badge_id: StringName) -> Texture2D:
	if badge_id.is_empty() or badge_id == BADGE_UNKNOWN_ID:
		return null
	return _load(badge_icon_path(badge_id))


## Gabarit peint d'un badge non obtenu (il ne dit rien du badge) ; null s'il manque.
static func badge_unknown() -> Texture2D:
	return _load(badge_icon_path(BADGE_UNKNOWN_ID))


static func zone_preview_path(zone_id: StringName) -> String:
	return ZONE_DIR + String(zone_id) + EXTENSION


## Aperçu peint de [param zone_id] (16:9) ; null si la zone n'en a pas encore.
static func zone_preview(zone_id: StringName) -> Texture2D:
	return _load(zone_preview_path(zone_id))


## Image partagée de [param path] (illustration de Kanto…), null si absente.
static func texture(path: String) -> Texture2D:
	return _load(path) if not path.is_empty() else null


## Région (pixels de l'image, rapport ZONE_ASPECT) de l'illustration de taille [param image_size]
## qui entoure le rectangle [param area] d'une zone, centrée sur lui et gardée dans l'image ;
## vide si l'aire est vide.
static func zone_crop(area: Rect2, image_size: Vector2) -> Rect2:
	if not area.has_area() or image_size.x <= 0.0 or image_size.y <= 0.0:
		return Rect2()
	var height := maxf(maxf(area.size.y, area.size.x / ZONE_ASPECT) * 1.6, ZONE_CROP_MIN_HEIGHT)
	var wanted := Vector2(height * ZONE_ASPECT, height)
	if wanted.x > image_size.x:
		wanted *= image_size.x / wanted.x
	if wanted.y > image_size.y:
		wanted *= image_size.y / wanted.y
	var origin := area.get_center() - wanted * 0.5
	origin.x = clampf(origin.x, 0.0, image_size.x - wanted.x)
	origin.y = clampf(origin.y, 0.0, image_size.y - wanted.y)
	return Rect2(origin, wanted)


## Vignette 128 px de l'artwork n° [param number] (même objet à chaque appel) ; null pour 0.
static func pokemon_thumbnail(number: int) -> Texture2D:
	return PokedexArt.thumbnail(number)


## Grand artwork n° [param number], resserré sur son cadre utile ; null pour 0.
static func pokemon_portrait(number: int) -> Texture2D:
	return PokedexArt.portrait(number)


## Image peinte d'un œuf (JOH0) : la même pour tous, elle ne dit rien de ce qu'il contient.
static func egg() -> Texture2D:
	return _load(EGG_PATH)


## Vignette d'un membre de l'équipe : l'œuf si [param is_egg] (jamais l'artwork de son espèce),
## sinon [method pokemon_thumbnail].
static func member_thumbnail(number: int, is_egg: bool) -> Texture2D:
	return egg() if is_egg else pokemon_thumbnail(number)


## Grand portrait d'un membre de l'équipe : l'œuf si [param is_egg], sinon
## [method pokemon_portrait].
static func member_portrait(number: int, is_egg: bool) -> Texture2D:
	return egg() if is_egg else pokemon_portrait(number)


static func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var texture: Texture2D = null
	if ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	_cache[path] = texture
	return texture
