class_name BattleViews
extends RefCounted
## Traduit l'état du combat en vues de l'interface ([BattleCardView], [BattleMoveView]) :
## des chaînes et des entiers, pour que les composants de `game/ui/battle/` ne connaissent
## ni le moteur ni les données (jalon-04.md §3.8, §14.2). Classe pure, statique.

## Analyste (CO-13) : efficacité écrite sur la carte de capacité.
const HINT_SUPER: String = "Super efficace"
const HINT_WEAK: String = "Peu efficace"
const HINT_NONE: String = "Sans effet"

## Actions de la grille disponibles contre un Pokémon sauvage (jalons 5B et 5D) : ATTAQUER, SAC
## (lancer une Ball) et FUITE ; ÉQUIPE s'y ajoute par [method with_team] (jalon 7).
## Clés : ActionGrid.ACTIONS.
const WILD_BATTLE_ACTIONS: Dictionary[StringName, bool] = {
	&"attack": true, &"bag": true, &"run": true,
}

## Actions de la grille disponibles contre [param trainer] : ATTAQUER, et SAC si
## [member TrainerData.allow_bag] (décision de Kevin du 2026-10-03 : SAC contre tous les
## Dresseurs ; le combat du labo le garde muet, décision n° 12). ÉQUIPE et FUITE restent
## atténués (pas de changement de Pokémon, pas de fuite contre un dresseur). Sans dresseur :
## SAC permis. ÉQUIPE s'y ajoute par [method with_team] (jalon 7). Clés : ActionGrid.ACTIONS.
static func trainer_actions(trainer: TrainerData) -> Dictionary[StringName, bool]:
	var actions: Dictionary[StringName, bool] = {&"attack": true}
	if trainer == null or trainer.allow_bag:
		actions[&"bag"] = true
	return actions


## [param actions] avec ÉQUIPE active si l'équipe du joueur compte au moins deux Pokémon
## ([param party_size]) ; seul, il n'aurait personne à envoyer (ÉQUIPE reste atténué, le combat du
## labo ne change pas). Défaut du jalon 7 (jalon-07.md §15.23). Copie : l'original ne change pas.
static func with_team(actions: Dictionary[StringName, bool],
		party_size: int) -> Dictionary[StringName, bool]:
	var result := actions.duplicate()
	if party_size > 1:
		result[&"team"] = true
	return result


## Le panneau ÉQUIPE (jalon 7) : un [BattlePartyView] par Pokémon de l'équipe du joueur, dans
## l'ordre de l'équipe ; le Pokémon en jeu est « actif » ; [member BattlePartyView.can_send]
## suit [method Battle.check_switch], et la raison vient de [param texts]
## (« switch_reason_active », « switch_reason_fainted ») ; Pokémon du joueur piégé (jalon 12,
## [method Battle.is_player_trapped]) : aucun changement volontaire, « switch_reason_trapped »
## sur les cartes qui pourraient sinon être envoyées (le remplacement après un K.O. reste libre).
## [param baton_pass] : choix du Pokémon qui reçoit le Relais (Johto, lot 3b), jamais retenu.
static func party(battle: Battle, data: PokemonData,
		texts: BattleText, baton_pass: bool = false) -> Array[BattlePartyView]:
	var views: Array[BattlePartyView] = []
	var side := battle.get_player_side()
	var active := side.active.pokemon if side.active != null else null
	var chart := data.get_type_chart()
	var members := side.party.get_all()
	for i: int in members.size():
		var pokemon := members[i]
		var view := BattlePartyView.new()
		view.party_index = i
		view.species_id = EggRules.shown_species(pokemon)
		view.display_name = pokemon.display_name(data)
		view.egg = pokemon.is_egg()
		# Un œuf (JOH0) ne dit rien de ce qu'il contient : ni niveau, ni PV, ni type, ni image.
		view.level = 1 if view.egg else pokemon.level
		view.hp = 1 if view.egg else pokemon.hp
		view.max_hp = 1 if view.egg else pokemon.max_hp()
		var species := data.get_species(view.species_id) if not view.egg else null
		if species != null:
			view.dex_number = species.dex
			view.type_ids = species.types.duplicate()
			for type: StringName in species.types:
				view.type_names.append(chart.get_type_name(type))
		view.status_text = "" if view.egg else StatusView.text(pokemon)
		view.active = pokemon == active and not pokemon.is_fainted()
		var check := battle.check_switch(i)
		# Relais (Johto, lot 3b) passe outre piège et Regard Noir.
		var trapped := check == Battle.SwitchCheck.OK and battle.is_player_trapped() \
			and not battle.needs_replacement() and not baton_pass
		view.can_send = check == Battle.SwitchCheck.OK and not trapped
		if trapped:
			view.reason = texts.get_template(&"switch_reason_trapped")
		match check:
			Battle.SwitchCheck.ACTIVE:
				view.reason = texts.get_template(&"switch_reason_active")
			Battle.SwitchCheck.FAINTED:
				view.reason = texts.get_template(&"switch_reason_fainted")
			Battle.SwitchCheck.EGG: # JOH0
				view.reason = texts.get_template(&"switch_reason_egg")
		views.append(view)
	return views


## Carte d'information du Pokémon envoyé par [param event] (SENT_OUT) : nom, sexe, niveau,
## PV et statut (« PSN » dès l'entrée, jalon 9) ; PV chiffrés du côté du joueur seulement
## (dossier 05 §5). SPECTRE (jalon 19) : un événement masqué cache le niveau (« Nv. ?? »).
static func card(event: BattleEvent) -> BattleCardView:
	var view := BattleCardView.new(event.pokemon_name, card_gender(event.gender), event.level,
		event.hp, event.max_hp, event.side == BattleEvent.SideId.PLAYER)
	view.status = event.status
	view.level_hidden = event.disguised
	return view


## Vrai si la carte d'un Pokémon sauvage de l'espèce [param species] porte la Poké Ball « déjà
## capturé » : l'espèce est capturée dans [param pokedex], et Chen a activé le Pokédex
## ([param flags], règle de déblocage : rien du Pokédex n'est visible avant).
static func already_caught(species: StringName, pokedex: Pokedex, flags: StoryFlags) -> bool:
	return pokedex != null and flags != null \
		and flags.has_flag(StoryFlags.POKEDEX_ACTIVATED) and pokedex.is_caught(species)


## Libellé court de [param stat] pour la puce de cran de la carte (« ATT ») : celui de
## [param texts] (« stage_labels »), sinon l'identifiant en majuscules.
static func stage_label(stat: StringName, texts: BattleText) -> String:
	var label := texts.stage_label(stat) if texts != null else ""
	return label if not label.is_empty() else String(stat).to_upper()


## Sexe du modèle Pokémon → sexe affiché par la carte.
static func card_gender(gender: Pokemon.Gender) -> BattleCardView.Gender:
	match gender:
		Pokemon.Gender.MALE:
			return BattleCardView.Gender.MALE
		Pokemon.Gender.FEMALE:
			return BattleCardView.Gender.FEMALE
	return BattleCardView.Gender.NONE


## Cartes des capacités de [param pokemon], dans l'ordre de ses emplacements (1 à 4) :
## nom, type (identifiant et nom affiché), catégorie, PP restants et max, puissance,
## précision, description. Une capacité inconnue des données est omise (push_error).
static func moves(pokemon: Pokemon, data: PokemonData) -> Array[BattleMoveView]:
	return slot_views(pokemon.moves, data)


## Cartes de [param slots] (capacités d'un [Battler] en combat : celles de Morphing comprises).
static func slot_views(slots: Array[MoveSlot], data: PokemonData) -> Array[BattleMoveView]:
	var views: Array[BattleMoveView] = []
	var chart := data.get_type_chart()
	for slot: MoveSlot in slots:
		var move := data.get_move(slot.move_id)
		if move == null:
			push_error("BattleViews : capacité inconnue « %s »" % slot.move_id)
			continue
		views.append(BattleMoveView.new(move.name, move.type, chart.get_type_name(move.type),
			move_category(move.category), slot.pp, slot.max_pp, move.power, move.accuracy,
			move.description))
	return views


## Carte de la capacité [param move_id] proposée à l'apprentissage (panneau d'oubli, jalon
## 5C) : PP pleins (elle n'a jamais servi). Null si la capacité est inconnue des données.
static func offered_move(move_id: StringName, data: PokemonData) -> BattleMoveView:
	var move := data.get_move(move_id)
	if move == null:
		push_error("BattleViews : capacité inconnue « %s »" % move_id)
		return null
	return BattleMoveView.new(move.name, move.type,
		data.get_type_chart().get_type_name(move.type), move_category(move.category),
		move.pp, move.pp, move.power, move.accuracy, move.description)


## Lignes du bilan de fin de combat ([ExpSummaryRowView], demande n° 1), une par Pokémon de
## [param summary], dans l'ordre de l'équipe : « +11 XP », « Nv. 8 », puis pour chaque niveau
## gagné « Nv. 9 » et les gains de statistiques cumulés jusque-là. Les vignettes sont posées
## par l'appelant (textures).
static func exp_summary(summary: ExpSummary, texts: BattleText) -> Array[ExpSummaryRowView]:
	var rows: Array[ExpSummaryRowView] = []
	for entry: ExpSummaryEntry in summary.get_entries():
		var row := ExpSummaryRowView.new()
		row.display_name = entry.pokemon_name
		row.gain_text = texts.summary_exp(entry.exp_gained)
		row.start_level_text = texts.summary_level(entry.start_level)
		for i: int in entry.levels_gained():
			row.level_texts.append(texts.summary_level(entry.level_ups[i].level))
			row.stat_texts.append(texts.summary_stats(entry.stat_gains(i + 1)))
		row.segments = entry.segments.duplicate()
		row.points = entry.points.duplicate()
		rows.append(row)
	return rows


## Catégorie du modèle → catégorie affichée par la fiche.
static func move_category(category: MoveData.Category) -> BattleMoveView.Category:
	match category:
		MoveData.Category.SPECIAL:
			return BattleMoveView.Category.SPECIAL
		MoveData.Category.STATUS:
			return BattleMoveView.Category.STATUS
	return BattleMoveView.Category.PHYSICAL


## Objets du Sac de combat ([BagEntryView]) : enveloppe de [method BagQuery.entries] dans
## [param context] (combat sauvage par défaut, pertinence : Balls puis soins ; combat de
## dresseur : les Balls n'y sont pas utilisables). Un objet inconnu de [param items] est omis
## (push_error). Nom au singulier, catégorie en identifiant des données ;
## [member BagEntryView.usable] selon les règles des données (Balls et soins).
static func bag_entries(bag: Bag, items: ItemLibrary,
		context: StringName = BagQuery.CONTEXT_WILD_BATTLE) -> Array[BagEntryView]:
	return BagQuery.entries(bag, items, context)


## Remplit [member BattleMoveView.hint] : rien pour une capacité de statut ou neutre.
static func _add_hints(views: Array[BattleMoveView], slots: Array[MoveSlot],
		foe_types: Array[StringName], data: PokemonData) -> void:
	var chart := data.get_type_chart()
	var index := 0
	for slot: MoveSlot in slots:
		var move := data.get_move(slot.move_id)
		if move == null:
			continue
		if move.category != MoveData.Category.STATUS and not move.typeless:
			views[index].hint = hint_for(chart.multiplier(move.type, foe_types))
		index += 1


## Texte d'efficacité d'un multiplicateur de types ; "" s'il est neutre.
static func hint_for(multiplier: float) -> String:
	if multiplier == 0.0:
		return HINT_NONE
	if multiplier > 1.0:
		return HINT_SUPER
	return HINT_WEAK if multiplier < 1.0 else ""


## Cartes des capacités du Pokémon du joueur en jeu ([method moves]) ; celle que bloque Entrave
## (jalon 12, [method Battle.get_disabled_move]) est marquée [member BattleMoveView.blocked],
## libellé « move_disabled_label » de [param texts] (« BLOQUÉE »).
## [param show_hints] (Analyste, CO-13) : chaque carte dit son efficacité sur l'adversaire en jeu.
static func player_moves(battle: Battle, data: PokemonData, texts: BattleText,
		show_hints: bool = false) -> Array[BattleMoveView]:
	var own := battle.get_player_side().active
	var views := slot_views(own.moves, data)
	var foe := battle.get_foe_side().active
	if show_hints and foe != null:
		_add_hints(views, own.moves, foe.types, data)
	var slot := battle.get_disabled_move()
	if slot != Battle.NO_LOCK and slot < views.size():
		views[slot].blocked = true
		views[slot].blocked_text = texts.get_template(&"move_disabled_label") \
			if texts != null else ""
	return views
