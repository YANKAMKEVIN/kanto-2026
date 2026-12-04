extends GutTest
## Un œuf ne trahit rien de ce qu'il contient (JOH0, `jalon-joh0.md` §2.9 ; correctif du
## 2026-12-04 : l'écran Équipe montrait Togepi). Le nom, les vues (Équipe, fiche, Stockage, combat,
## choix d'un Pokémon), la recherche du Stockage, les souvenirs, et les règles qui le laisseraient
## deviner (objets, CT, pierres, évolution, échange, Pension, capacités de terrain, favori).
## Vérifié sur **tous** les œufs que le jeu donne (`give_egg` des données).

const GameStateScript := preload("res://game/autoload/game_state.gd")
const SECRET := "Togepi"

var _data: PokemonData
var _items: ItemLibrary
var _zones: ZoneLibrary


func before_all() -> void:
	_data = PokemonData.new()
	assert_true(_data.load_dir(), "\n".join(_data.get_errors()))
	_items = ItemLibrary.new()
	assert_true(_items.load_dir(), "\n".join(_items.get_errors()))
	_zones = ZoneLibrary.new()
	_zones.load_file()


func after_each() -> void:
	Evolution.set_current_period(&"")


func _egg(species: StringName = &"togepi", steps: int = 2000) -> Pokemon:
	var egg := EggRules.create(_data, species, steps, GameRng.new(4))
	egg.ensure_uid()
	return egg


func _mon(species: StringName, level: int) -> Pokemon:
	var mon := PokemonFactory.create(_data, species, level, GameRng.new(1))
	mon.ensure_uid()
	return mon


## Équipe : un Pokémon debout, puis l'œuf.
func _party(egg: Pokemon) -> Party:
	var party := Party.new()
	party.add(_mon(&"charmander", 20))
	party.add(egg)
	return party


## Toutes les chaînes d'un objet de vue (champs texte, tableaux de textes, sous-vues).
func _strings(value: Variant, into: PackedStringArray, depth: int = 0) -> void:
	if depth > 4:
		return
	if value is String or value is StringName:
		into.append(String(value))
	elif value is Array or value is PackedStringArray:
		for item: Variant in value:
			_strings(item, into, depth + 1)
	elif value is Dictionary:
		for key: Variant in value:
			_strings(value[key], into, depth + 1)
	elif value is RefCounted:
		for property: Dictionary in (value as Object).get_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_strings((value as Object).get(property["name"]), into, depth + 1)


func _assert_silent(view: Variant, species: SpeciesData, where: String) -> void:
	var texts := PackedStringArray()
	_strings(view, texts)
	for text: String in texts:
		assert_false(text.containsn(species.name), "%s : « %s » nomme l'espèce" % [where, text])
		assert_false(text.to_lower() == String(species.id), "%s : identifiant d'espèce" % where)


# --- Nom -----------------------------------------------------------------------------------------

func test_an_egg_is_named_egg_until_it_hatches_even_with_a_nickname() -> void:
	var egg := _egg()
	assert_eq(egg.display_name(_data), "Œuf")
	assert_eq(EggRules.NAME, Pokemon.EGG_NAME)
	egg.nickname = "Toto"
	assert_eq(egg.display_name(_data), "Œuf", "pas de surnom tant qu'il n'a pas éclos")
	egg.nickname = ""
	assert_eq(EggRules.shown_species(egg), &"")
	assert_eq(EggRules.shown_dex(egg, _data), 0)
	var state: Node = autofree(GameStateScript.new())
	state.new_game(3)
	state.party.add(egg)
	assert_true(EggRules.hatch(egg, state, &"goldenrod_city"))
	assert_eq(egg.display_name(_data), SECRET, "éclos : il porte son nom")
	assert_eq(EggRules.shown_species(egg), &"togepi")
	assert_eq(EggRules.shown_dex(egg, _data), 175)
	assert_eq(EggRules.shown_species(null), &"")
	assert_eq(EggRules.shown_dex(null, _data), 0)


# --- Vues ----------------------------------------------------------------------------------------

func test_member_view_of_an_egg_carries_nothing_of_the_species() -> void:
	var egg := _egg()
	egg.hp = 3
	var view := DashboardViews.member(egg, 1, _data)
	assert_true(view.is_valid())
	assert_true(view.egg)
	assert_eq(view.display_name, "Œuf")
	assert_eq(view.species_id, &"", "l'écran ne peut pas en déduire un sprite")
	assert_eq(view.dex_number, 0, "ni un artwork")
	assert_eq(view.gender, BattleCardView.Gender.NONE)
	assert_eq([view.level, view.hp, view.max_hp], [1, 1, 1], "ni niveau ni PV réels")
	assert_eq(view.status_text, EggRules.HINT_CALM)
	_assert_silent(view, _data.get_species(&"togepi"), "membre")
	# Le même Pokémon, éclos, retrouve tout.
	egg.egg_steps = 0
	var hatched := DashboardViews.member(egg, 1, _data)
	assert_false(hatched.egg)
	assert_eq(hatched.species_id, &"togepi")
	assert_eq(hatched.dex_number, 175)
	assert_eq(hatched.display_name, SECRET)
	assert_eq(hatched.level, 5)


func test_sheet_of_an_egg_has_no_type_stat_move_exp_or_evolution() -> void:
	var egg := _egg()
	var pokedex := Pokedex.new()
	pokedex.mark_caught(&"togepi", &"route_1")
	pokedex.mark_seen(&"togetic", &"route_1")
	var sheet := TeamViews.sheet(egg, 0, _data, _zones, pokedex, true)
	assert_true(sheet.is_valid(), "une fiche d'œuf est affichable")
	assert_eq(sheet.species_name, "Œuf")
	assert_eq(sheet.type_ids.size(), 0)
	assert_eq(sheet.type_names.size(), 0)
	assert_eq(sheet.stats.size(), 0)
	assert_eq(sheet.moves.size(), 0)
	assert_eq(sheet.evolution.size(), 0)
	assert_eq(sheet.evolution_text, "")
	assert_eq(sheet.exp_text, "")
	assert_eq(sheet.exp_remaining_text, "")
	assert_eq(sheet.exp_fraction, 0.0)
	assert_not_null(sheet.history)
	assert_true(sheet.history.is_empty(), "pas de rencontre avant l'éclosion")
	_assert_silent(sheet, _data.get_species(&"togepi"), "fiche")
	# Une fiche d'œuf qui porterait un type n'est pas valide.
	sheet.type_ids.append(&"fairy")
	sheet.type_names.append("Fée")
	assert_false(sheet.is_valid())


func test_team_view_gives_an_egg_no_companion_and_no_field_move() -> void:
	var state: Node = autofree(GameStateScript.new())
	state.new_game(3)
	state.party.add(_mon(&"pikachu", 12))
	var egg := _egg(&"abra")
	state.party.add(egg)
	state.flags.set_flag(StoryFlags.POKEDEX_ACTIVATED)
	var catalog := CompanionCatalog.new()
	catalog.load_file()
	var unlocks := MenuUnlocks.new(state.flags, state.party)
	var moves: Array[StringName] = [&"teleport"]
	assert_true(egg.knows_move(&"teleport"), "l'œuf d'Abra connaît Téléport (donnée du test)")
	var view := TeamViews.build(state.party, _data, _zones, state.pokedex, unlocks, catalog,
		"", moves)
	var sheet := view.sheet_at(1)
	assert_true(sheet.member.egg)
	assert_eq(sheet.companion_action, PokemonSheetView.CompanionAction.NONE)
	assert_eq(sheet.field_moves.size(), 0)
	assert_false(CompanionRules.is_eligible(egg, catalog))
	_assert_silent(view, _data.get_species(&"abra"), "équipe")


func test_storage_views_and_search_treat_an_egg_as_an_egg() -> void:
	var state: Node = autofree(GameStateScript.new())
	state.new_game(3)
	state.party.add(_mon(&"charmander", 20))
	var egg := _egg()
	state.party.add(egg)
	var card := StorageViews.card(egg, StorageRules.Place.PARTY, 1, _data)
	assert_true(card.member.egg)
	assert_eq(card.member.dex_number, 0)
	_assert_silent(card, _data.get_species(&"togepi"), "carte du Stockage")
	# Recherche et tri : par « Œuf », jamais par l'espèce.
	var stored: Array[Pokemon] = [_mon(&"pidgey", 9), egg, _mon(&"togepi", 30)]
	assert_eq(StorageQuery.order(stored, _data, "toge"), [2] as Array[int],
		"chercher l'espèce ne trouve pas l'œuf")
	assert_eq(StorageQuery.order(stored, _data, "oeuf"), [1] as Array[int])
	assert_eq(StorageQuery.order(stored, _data, "", StorageQuery.Sort.SPECIES),
		[1, 0, 2] as Array[int], "sans numéro : en tête, pas à la place de Togepi")
	assert_eq(StorageQuery.order(stored, _data, "", StorageQuery.Sort.LEVEL),
		[2, 0, 1] as Array[int], "sans niveau : en queue")
	assert_eq(StorageQuery.order(stored, _data, "", StorageQuery.Sort.TYPE).back(), 1,
		"sans type : en queue")
	# Le refus de libération parle d'un œuf.
	var result := StorageRules.release(state.party, state.storage, StorageRules.Place.PARTY, 1)
	assert_eq(result.status, StorageRules.Status.EGG)
	assert_false(StorageViews.result_text(result, _data).containsn(SECRET))


func test_battle_party_view_of_an_egg_shows_no_species_level_or_type() -> void:
	var egg := _egg()
	var party := _party(egg)
	var foes := Party.new()
	foes.add(_mon(&"rattata", 3))
	var battle := Battle.new(BattleSide.new(party, true), BattleSide.new(foes, false, ""), _data,
		GameRng.new(1), BattleRules.for_wild())
	battle.start()
	var texts := BattleText.new()
	texts.load_file()
	var views := BattleViews.party(battle, _data, texts)
	var view := views[1]
	assert_true(view.is_valid())
	assert_true(view.egg)
	assert_false(views[0].egg)
	assert_eq(view.display_name, "Œuf")
	assert_eq(view.species_id, &"")
	assert_eq(view.dex_number, 0)
	assert_eq(view.type_ids.size(), 0)
	assert_eq(view.type_names.size(), 0)
	assert_eq([view.level, view.hp, view.max_hp], [1, 1, 1])
	assert_false(view.can_send)
	assert_eq(view.reason, "Un œuf ne peut pas combattre.")
	_assert_silent(view, _data.get_species(&"togepi"), "panneau ÉQUIPE du combat")


func test_bag_pickers_name_an_egg_egg_and_refuse_every_item() -> void:
	var egg := _egg()
	egg.hp = 1
	egg.status = StatusRules.POISON
	var party := _party(egg)
	var bag := Bag.new()
	for id: StringName in [&"potion", &"antidote", &"revive", &"rare_candy", &"hp_up", &"ether",
			&"pp_up", &"tm06", &"moon_stone"]:
		assert_not_null(_items.get_item(id), "objet du test : %s" % id)
		bag.add(id, 2)
		var picker := BagQuery.targets(party, bag, _items.get_item(id), ItemUse.CONTEXT_TEAM,
			_data)
		assert_eq(picker.targets.size(), 2)
		assert_false(picker.targets[1].usable, "%s : jamais sur un œuf" % id)
		assert_true(picker.targets[1].member.egg)
		_assert_silent(picker, _data.get_species(&"togepi"), "choix du Pokémon (%s)" % id)
	var opened := BagQuery.view(bag, _items, ItemUse.CONTEXT_TEAM, BagQuery.Sort.RELEVANCE, &"",
		party, 1, _data)
	assert_eq(opened.target_name, "Œuf")
	_assert_silent(opened, _data.get_species(&"togepi"), "Sac ouvert sur l'œuf")


# --- Règles --------------------------------------------------------------------------------------

func test_items_have_no_effect_on_an_egg_and_nothing_is_consumed() -> void:
	var egg := _egg()
	egg.hp = 1
	egg.status = StatusRules.POISON
	var bag := Bag.new()
	bag.add(&"potion", 1)
	bag.add(&"antidote", 1)
	bag.add(&"revive", 1)
	for id: StringName in [&"potion", &"antidote"]:
		assert_eq(ItemUse.check(bag, _items.get_item(id), egg, ItemUse.CONTEXT_TEAM),
			ItemUse.Check.NO_EFFECT, String(id))
		assert_eq(ItemUse.apply(bag, _items.get_item(id), egg, ItemUse.CONTEXT_TEAM).check,
			ItemUse.Check.NO_EFFECT)
		assert_eq(bag.count_of(id), 1, "rien de consommé")
	egg.hp = 0
	assert_eq(ItemUse.check(bag, _items.get_item(&"revive"), egg, ItemUse.CONTEXT_TEAM),
		ItemUse.Check.NO_EFFECT)
	egg.hp = 1
	# Super Bonbon : « Sans effet », le niveau ne bouge pas.
	assert_eq(RareCandy.item_use_check(RareCandy.check(egg)), ItemUse.Check.NO_EFFECT)
	assert_null(RareCandy.apply(egg, _data))
	assert_eq(egg.level, 5)
	# Vitamine et PP.
	assert_eq(Vitamin.check(egg, _items.get_item(&"hp_up")), Vitamin.Check.NO_EFFECT)
	egg.moves[0].pp = 0
	assert_eq(PpItem.check(egg, _items.get_item(&"ether"), _data), PpItem.Check.NO_EFFECT)
	assert_eq(PpItem.check(egg, _items.get_item(&"pp_up"), _data), PpItem.Check.NO_EFFECT)
	assert_eq(PpItem.apply(egg, 0, _items.get_item(&"ether"), _data), 0)
	assert_eq(egg.moves[0].pp, 0)


func test_tm_and_stone_say_incompatible_for_an_egg() -> void:
	var tm := _items.get_item(&"tm06")
	var togepi := _mon(&"togepi", 5)
	assert_eq(TmTeach.check(togepi, tm, _data), TmTeach.Check.COMPATIBLE,
		"donnée du test : Togepi apprend la CT06")
	var egg := _egg()
	assert_eq(TmTeach.check(egg, tm, _data), TmTeach.Check.INCOMPATIBLE,
		"« COMPATIBLE » trahirait l'espèce")
	assert_eq(TmTeach.teach(egg, tm, _data), Pokemon.LearnResult.INVALID)
	var clefairy_egg := _egg(&"clefairy")
	assert_eq(StoneUse.check(_mon(&"clefairy", 5), &"moon_stone", _data),
		StoneUse.Check.COMPATIBLE)
	assert_eq(StoneUse.check(clefairy_egg, &"moon_stone", _data), StoneUse.Check.INCOMPATIBLE)
	var party := _party(clefairy_egg)
	assert_null(StoneUse.candidate(party, 1, &"moon_stone", _data))


func test_an_egg_never_evolves_by_level_bond_or_trade() -> void:
	var egg := _egg()
	egg.set_bond(BondRules.MAX)
	var hatched := _mon(&"togepi", 5)
	hatched.set_bond(BondRules.MAX)
	assert_eq(Evolution.level_up_target(hatched, _data), &"togetic", "donnée du test")
	assert_eq(Evolution.level_up_target(egg, _data), &"", "un œuf très attaché n'évolue pas")
	var party := _party(egg)
	var leveled: Array[int] = [1]
	assert_eq(Evolution.candidates(party, leveled, _data).size(), 0)
	var kadabra_egg := _egg(&"kadabra")
	assert_ne(LocalTrade.trade_target(_mon(&"kadabra", 20), _data), &"", "donnée du test")
	assert_eq(LocalTrade.trade_target(kadabra_egg, _data), &"")
	assert_eq(LocalTrade.candidates(_party(kadabra_egg), _data).size(), 0)


func test_fixed_trades_do_not_take_an_egg() -> void:
	var trades := InGameTrade.load_default()
	assert_gt(trades.ids().size(), 0)
	for id: StringName in trades.ids():
		var wanted := StringName(str(trades.get_trade(id)["wants"]))
		if not _data.has_species(wanted):
			continue
		var party := _party(_egg(wanted))
		assert_eq(trades.candidates(id, party).size(), 0, "%s : pas un œuf" % id)
		party.add(_mon(wanted, 10))
		assert_eq(trades.candidates(id, party), [2] as Array[int])


func test_daycare_refuses_an_egg_with_its_own_reason() -> void:
	var egg := _egg()
	var party := _party(egg)
	party.add(_mon(&"pidgey", 8))
	var daycare := Daycare.new()
	assert_eq(DaycareRules.can_deposit(daycare, party, 1), DaycareRules.Status.EGG)
	assert_eq(DaycareRules.deposit(daycare, party, 1, _data), DaycareRules.Status.EGG)
	assert_true(daycare.is_empty())
	assert_eq(party.size(), 3)
	assert_eq(DaycareRules.can_deposit(daycare, party, 2), DaycareRules.Status.OK)
	var pick := DaycareLines.pick_view(daycare, party, "T-5")
	assert_false(pick.can_pick(1))
	assert_eq(pick.refusal_text(1), DaycareLines.EGG_TEXT)
	var picker := pick.to_picker_view(_data)
	assert_false(picker.targets[1].usable)
	assert_eq(picker.targets[1].reason, "Un œuf ne peut pas être confié.")
	assert_true(picker.targets[1].member.egg)
	_assert_silent(picker, _data.get_species(&"togepi"), "écran du dépôt")


func test_an_egg_uses_no_field_move() -> void:
	var rules := FieldMoves.new()
	assert_true(rules.load_file(), "\n".join(rules.get_errors()))
	var bag := Bag.new()
	bag.add(&"hm01")
	var flags := StoryFlags.new()
	flags.set_flag(&"badge_cascade")
	var alone := Party.new()
	alone.add(_egg(&"charmander"))
	assert_eq(rules.check(&"cut", alone, bag, flags, _items, _data).state,
		FieldMoves.State.NO_POKEMON, "un œuf compatible ne coupe rien")
	alone.add(_mon(&"charmander", 12))
	var ready := rules.check(&"cut", alone, bag, flags, _items, _data)
	assert_eq(ready.state, FieldMoves.State.READY)
	assert_eq(ready.pokemon_index, 1)


func test_memories_skip_eggs() -> void:
	var egg := _egg()
	var party := _party(egg)
	var entry := HallOfFame.snapshot(party.get_all(), "Kevin", &"charmander", 10.0, "2026-12-04")
	assert_eq((entry["team"] as Array).size(), 1, "Panthéon : l'œuf n'y entre pas")
	assert_eq(entry["team"][0]["species"], "charmander")
	var moment := BadgeMoment.details(&"zephyr", party)
	assert_eq((moment[BadgeMoment.KEY_TEAM] as Array).size(), 1, "moment de badge")
	assert_eq(moment[BadgeMoment.KEY_TEAM][0][BadgeMoment.KEY_SPECIES], "charmander")


# --- Tous les œufs du jeu ------------------------------------------------------------------------

## Espèces de toutes les étapes « give_egg » des scènes du jeu (`data/cutscenes/`, à toute
## profondeur : une étape peut vivre dans une branche).
func _egg_species_of_the_game() -> Array[StringName]:
	var found: Array[StringName] = []
	var dir := "res://data/cutscenes/"
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".json"):
			_collect_eggs(JSON.parse_string(FileAccess.get_file_as_string(dir + file)), found)
	return found


func _collect_eggs(value: Variant, into: Array[StringName]) -> void:
	if value is Dictionary:
		for key: Variant in value:
			if str(key) == "give_egg" and value[key] is String:
				if not into.has(StringName(value[key])):
					into.append(StringName(value[key]))
			else:
				_collect_eggs(value[key], into)
	elif value is Array:
		for item: Variant in value:
			_collect_eggs(item, into)


func test_every_egg_the_game_gives_stays_secret_on_every_view() -> void:
	var species_ids := _egg_species_of_the_game()
	assert_true(species_ids.has(&"togepi"), "l'œuf de Togepi (JOH-01 §7)")
	for species_id: StringName in species_ids:
		var species := _data.get_species(species_id)
		assert_not_null(species, String(species_id))
		var egg := _egg(species_id)
		var where := "œuf de %s" % species_id
		assert_eq(egg.display_name(_data), "Œuf", where)
		var member := DashboardViews.member(egg, 0, _data)
		assert_eq(member.dex_number, 0, where)
		_assert_silent(member, species, where)
		_assert_silent(TeamViews.sheet(egg, 0, _data, _zones, Pokedex.new(), true), species, where)
		_assert_silent(StorageViews.card(egg, StorageRules.Place.STORAGE, 0, _data), species,
			where)
		for steps: int in [2000, 600, 12]:
			egg.egg_steps = steps
			assert_false(EggRules.hint_text(steps).containsn(species.name), where)
