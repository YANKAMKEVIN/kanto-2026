extends GutTest
## Un œuf à l'écran (JOH0, correctif du 2026-12-04 : l'Équipe montrait l'artwork de Togepi) :
## l'image de l'œuf ([method MenuArt.egg]) à la place de tout artwork, le nom « Œuf », ni niveau,
## ni PV, ni type, ni XP, ni onglets d'espèce, ni bouton d'objet ou de favori. Écrans : Équipe
## (liste, vedette, fiche), Pokémon de tête du tableau de bord, Stockage, choix d'un Pokémon
## (Sac, Pension, échange), panneau ÉQUIPE du combat.

const GameStateScript := preload("res://game/autoload/game_state.gd")
const MENU_SCENE := "res://game/ui/menu/trainer_menu.tscn"
const PICKER_SCENE: PackedScene = preload("res://game/ui/bag/party_picker.tscn")
const PANEL_SCENE := "res://game/ui/battle/battle_party_panel.tscn"
const WIDTHS: Array[int] = [1920, 2340]
const HEIGHT := 1080
const SECRET := "Togepi"

var _data: PokemonData
var _zones: ZoneLibrary
var _state: Node


func before_all() -> void:
	_data = PokemonData.new()
	_data.load_dir()
	_zones = ZoneLibrary.new()
	_zones.load_file()


## Équipe : Salamèche (favori), l'œuf de Togepi, Roucool ; [param egg_first] : l'œuf en tête.
func before_each() -> void:
	_state = GameStateScript.new()
	_state.new_game(7)
	_state.flags.set_flag(StoryFlags.POKEDEX_ACTIVATED)
	for spec: Array in [[&"charmander", 14], [&"pidgey", 12]]:
		var pokemon := PokemonFactory.create(_data, spec[0], spec[1], _state.rng)
		_state.party.add(pokemon)
		_state.stamp_meeting(pokemon, Pokemon.Origin.CAPTURE, &"route_1")
	_state.party.get_at(0).favorite = true
	var egg := EggRules.create(_data, &"togepi", EggRules.DEFAULT_STEPS, _state.rng)
	egg.ensure_uid()
	_state.party.add(egg)
	_state.party.swap(1, 2)


func after_each() -> void:
	_state.free()


func _team_view() -> TeamView:
	return TeamViews.build(_state.party, _data, _zones, _state.pokedex,
		MenuUnlocks.new(_state.flags, _state.party))


func _menu(width: int) -> TrainerMenu:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(width, HEIGHT)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child_autofree(viewport)
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as TrainerMenu
	menu.speed_scale = 0.0
	viewport.add_child(menu)
	return menu


## Source et cadre d'un artwork (un [AtlasTexture] neuf à chaque appel de [PokedexArt]).
func _region(texture: Texture2D) -> Array:
	var atlas := texture as AtlasTexture
	assert_not_null(atlas)
	return [atlas.atlas, atlas.region] if atlas != null else []


func _texts(node: Node, into: PackedStringArray) -> void:
	var control := node as Control
	if control != null and not control.is_visible_in_tree():
		return
	if node is Label or node is Button:
		into.append(str(node.get(&"text")))
	for child: Node in node.get_children():
		_texts(child, into)


func _assert_no_species_text(root: Node, where: String) -> void:
	var texts := PackedStringArray()
	_texts(root, texts)
	for text: String in texts:
		assert_false(text.containsn(SECRET), "%s : « %s »" % [where, text])
		assert_false(text.containsn("Fée"), "%s : type « %s »" % [where, text])


func test_team_screen_shows_an_egg_as_an_egg() -> void:
	for width: int in WIDTHS:
		var menu := _menu(width)
		menu.show_team(_team_view(), 1)
		menu.open_animated()
		await wait_frames(3)
		var team := menu.get_team()
		var slot := team.get_slot(1)
		assert_eq(slot.get_name_text(), "Œuf")
		assert_same(slot.get_thumb().texture, MenuArt.egg(), "l'image de l'œuf, pas un artwork")
		assert_not_null(MenuArt.egg(), "l'image de l'œuf existe")
		assert_eq(slot.get_level_text(), "", "pas de niveau")
		assert_eq(slot.get_hp_text(), "", "pas de PV")
		assert_false(slot.get_hp_bar().is_visible_in_tree())
		assert_eq(slot.get_status_text(), EggRules.HINT_CALM)
		assert_false(slot.is_favorite_shown())
		# Vedette : l'œuf en grand, sans niveau, type, PV ni XP.
		var showcase := team.get_showcase()
		assert_same(showcase.get_sprite().texture, MenuArt.egg())
		assert_eq(showcase.get_name_text(), "Œuf")
		assert_eq(showcase.get_level_text(), "")
		assert_eq(showcase.get_hp_text(), "")
		assert_eq(showcase.get_xp_text(), "")
		assert_eq(showcase.get_xp_remaining_text(), "")
		assert_eq(showcase.get_types().get_child_count(), 0)
		assert_eq(showcase.get_status_text(), EggRules.HINT_CALM)
		# Fiche : pas d'onglets, la page Histoire seule.
		var sheet := team.get_sheet()
		assert_true(sheet.is_egg())
		assert_false(sheet.get_tab_row().visible)
		assert_true(sheet.get_page(PokemonSheet.Tab.HISTORY).visible)
		assert_false(sheet.get_page(PokemonSheet.Tab.OVERVIEW).visible)
		assert_false(sheet.get_page(PokemonSheet.Tab.MOVES).visible)
		assert_eq(sheet.get_move_cards().size(), 0)
		assert_eq(sheet.get_stats_container().get_child_count(), 0)
		assert_false(sheet.get_evolution_section().visible)
		assert_eq(sheet.get_page_texts(PokemonSheet.Tab.HISTORY),
			[TeamViews.HISTORY_UNKNOWN] as Array[String])
		# Actions : ni objet, ni favori, ni compagnon ; DÉPLACER reste.
		assert_false(team.get_use_button().visible)
		assert_false(team.get_favorite_button().visible)
		assert_false(team.get_companion_button().visible)
		assert_true(team.get_move_button().visible)
		_assert_no_species_text(team, "Équipe %d" % width)
		# Un vrai Pokémon ensuite : tout revient, l'onglet choisi est gardé.
		menu.show_team(_team_view(), 0)
		await wait_frames(2)
		assert_false(sheet.is_egg())
		assert_true(sheet.get_tab_row().visible)
		assert_eq(sheet.get_tab(), PokemonSheet.Tab.OVERVIEW)
		assert_true(sheet.get_page(PokemonSheet.Tab.OVERVIEW).visible)
		assert_false(sheet.get_page(PokemonSheet.Tab.HISTORY).visible)
		assert_true(team.get_use_button().visible)
		assert_true(team.get_favorite_button().visible)
		assert_eq(showcase.get_level_text(), "Nv. 14")
		assert_ne(showcase.get_hp_text(), "")
		assert_eq(_region(showcase.get_sprite().texture), _region(MenuArt.pokemon_portrait(4)),
			"l'artwork de Salamèche")
		assert_eq(team.get_slot(0).get_level_text(), "Nv. 14")
		assert_same(team.get_slot(1).get_thumb().texture, MenuArt.egg(), "l'œuf reste un œuf")


func test_a_hatched_egg_shows_its_species_on_the_team_screen() -> void:
	var egg: Pokemon = _state.party.get_at(1)
	assert_true(EggRules.hatch(egg, _state, &"goldenrod_city"))
	var menu := _menu(WIDTHS[0])
	menu.show_team(_team_view(), 1)
	menu.open_animated()
	await wait_frames(3)
	var team := menu.get_team()
	assert_eq(team.get_slot(1).get_name_text(), SECRET)
	assert_same(team.get_slot(1).get_thumb().texture, MenuArt.pokemon_thumbnail(175))
	assert_eq(team.get_slot(1).get_level_text(), "Nv. 5")
	assert_eq(_region(team.get_showcase().get_sprite().texture),
		_region(MenuArt.pokemon_portrait(175)), "l'artwork de Togepi")
	assert_true(team.get_sheet().get_tab_row().visible)
	assert_true(team.get_use_button().visible)
	# Sa fiche se construit (l'origine « œuf » a son libellé) et raconte l'éclosion.
	team.get_sheet().select_tab(PokemonSheet.Tab.HISTORY)
	var history := team.get_sheet().get_page_texts(PokemonSheet.Tab.HISTORY)
	assert_true(history.has("Éclos à"), str(history))
	assert_eq(TeamViews.PLACE_LABELS.size(), Pokemon.Origin.size(),
		"chaque origine a son libellé de lieu")


func test_dashboard_lead_card_shows_an_egg_in_first_place() -> void:
	_state.party.swap(0, 1)
	var view := DashboardViews.member(_state.party.get_at(0), 0, _data)
	var card := LeadPokemonCard.new()
	add_child_autofree(card)
	card.size = Vector2(600, UiTokens.MENU_LEAD_HEIGHT)
	card.setup(view)
	await wait_frames(2)
	assert_eq(card.get_name_text(), "Œuf")
	assert_same(card.get_thumb().texture, MenuArt.egg())
	assert_eq(card.get_level_text(), "")
	assert_eq(card.get_hp_text(), "")
	assert_eq(card.get_status_text(), EggRules.HINT_CALM)
	_assert_no_species_text(card, "Pokémon de tête")


func test_storage_screen_shows_an_egg_as_an_egg() -> void:
	var menu := _menu(WIDTHS[0])
	var selection := StorageSelection.new(StorageRules.Place.PARTY, 1)
	menu.show_storage(StorageViews.build(_state, _data, selection))
	menu.open_animated()
	await wait_frames(3)
	var storage := menu.get_storage()
	var card := storage.get_party_cards()[1]
	assert_eq(card.get_name_text(), "Œuf")
	assert_same(card.get_thumb().texture, MenuArt.egg())
	assert_eq(card.get_level_text(), "")
	assert_eq(card.get_hp_text(), "")
	var showcase := storage.get_showcase()
	assert_same(showcase.get_sprite().texture, MenuArt.egg())
	assert_eq(showcase.get_name_text(), "Œuf")
	assert_eq(showcase.get_level_text(), "")
	assert_eq(showcase.get_types().get_child_count(), 0)
	_assert_no_species_text(storage, "Stockage")


func test_party_picker_card_shows_an_egg_as_an_egg() -> void:
	var bag := Bag.new()
	bag.add(&"potion", 1)
	var items := ItemLibrary.new()
	items.load_dir()
	var view := BagQuery.targets(_state.party, bag, items.get_item(&"potion"),
		ItemUse.CONTEXT_TEAM, _data)
	var picker := PICKER_SCENE.instantiate() as PartyPicker
	picker.speed_scale = 0.0
	picker.haptics_enabled = false
	picker.size = Vector2(1200, 700)
	add_child_autofree(picker)
	picker.show_targets(view)
	await wait_frames(2)
	var card := picker.get_cards()[1]
	assert_eq(card.get_name_text(), "Œuf")
	assert_same(card.get_thumb_texture(), MenuArt.egg())
	assert_eq(card.get_level_text(), "")
	assert_eq(card.get_hp_text(), "")
	assert_false(card.get_target().usable)
	assert_eq(picker.get_cards()[0].get_level_text(), "Nv. 14")
	_assert_no_species_text(picker, "choix du Pokémon")


func test_battle_party_panel_shows_an_egg_as_an_egg() -> void:
	var foes := Party.new()
	foes.add(PokemonFactory.create(_data, &"rattata", 3, GameRng.new(9)))
	var battle := Battle.new(BattleSide.new(_state.party, true), BattleSide.new(foes, false, ""),
		_data, GameRng.new(1), BattleRules.for_wild())
	battle.start()
	var texts := BattleText.new()
	texts.load_file()
	var screen := Control.new()
	screen.size = Vector2(1920, HEIGHT)
	add_child_autofree(screen)
	var panel := (load(PANEL_SCENE) as PackedScene).instantiate() as BattlePartyPanel
	screen.add_child(panel)
	BattleHudLayout.place(panel, BattleHudLayout.Slot.PARTY)
	panel.haptics_enabled = false
	panel.speed_scale = 0.0
	panel.show_party(BattleViews.party(battle, _data, texts), false, "Qui envoyer au combat ?")
	await wait_process_frames(2)
	var card := panel.get_cards()[1]
	assert_eq(card.get_name_text(), "Œuf")
	assert_same(card.get_thumb_texture(), MenuArt.egg())
	assert_eq(card.get_level_text(), "")
	assert_eq(card.get_hp_text(), "")
	assert_eq(card.get_type_count(), 0)
	assert_eq(card.get_reason_text(), "Un œuf ne peut pas combattre.")
	assert_eq(panel.get_cards()[0].get_level_text(), "Nv. 14")
	_assert_no_species_text(panel, "panneau ÉQUIPE")
