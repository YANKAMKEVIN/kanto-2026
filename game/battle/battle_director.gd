class_name BattleDirector
extends Node
## Le seul à jouer un combat (jalon-04.md §14.2). Il construit les camps, joue le moteur
## ([Battle]), découpe chaque [BattleEvent] du journal en temps de mise en scène
## ([BattlePlayback] → [BattleBeat]) et les joue sur le [BattleStage] (le décor recomposé et
## les Pokémon) et la [BattleHud] (cartes, barres de PV, messages). La boucle de choix passe
## par les signaux de la HUD ; la fin par [BattleConclusion] (soin ; argent gagné contre un
## dresseur vaincu, versé par [code]add_money[/code] de [GameState], jalon 7 ; pièces du
## Jackpot ramassées après une victoire ou une capture, jalon 15).
## XP (jalon 5C, revu par la demande n° 1 du 2026-10-06) : pendant le combat, EXP_GAINED et
## LEVEL_UP ne montrent rien (la carte du Pokémon en jeu garde son ancien niveau et ses PV
## max jusqu'à la fin du bilan) ; le directeur les note dans un [ExpSummary]. À la fin du
## combat, après sa dernière phrase (et l'argent gagné), après une victoire ou une capture
## seulement : le [b]bilan de fin de combat[/b] ([ExpSummaryCard] : une ligne par Pokémon qui
## a gagné de l'XP ; rien si aucun), puis la sortie. Après une défaite, l'XP reste, rien n'est
## montré.
## Capacités (décision de Kevin du 2026-10-06, « comme dans Rouge/Bleu ») : MOVE_LEARNED et
## MOVE_FORGET_OFFERED sont joués à leur place dans le journal, juste après le K.O. adverse qui
## les a produits, avant l'envoi du Pokémon suivant ou la fin du combat. « X apprend Y ! »
## attend un toucher ; MOVE_FORGET_OFFERED suspend la lecture : le bandeau sort, le
## [MoveForgetPanel] fait choisir la capacité à oublier (ou aucune), puis la phrase suit. La
## capacité est utilisable dès le tour suivant (la grille relit les capacités à chaque choix) ;
## la carte de PV garde l'ancien niveau jusqu'au bilan (défaut). Le déroulé « apprendre /
## oublier » vit dans le [MoveLearnPrompt] (jalon 9, partagé avec l'évolution).
## Évolution (jalon 9, jalon-09.md §2.3) : après une victoire ou une capture, après le bilan et
## avant la sortie de la vue de combat, l'[EvolutionDirector] branché par
## [method set_evolution_director] joue les évolutions des Pokémon qui ont gagné un niveau
## ([method Evolution.candidates]) ; le verrou reste posé, [signal battle_finished] vient après.
##
## Il ne lit aucun autoload : il reçoit [GameState] par [method setup] et la carte par
## [method run] (appelée par l'étape « battle » du [CutsceneDirector]). Il n'appelle jamais
## [SceneRouter] et ne touche au monde que par le [BattleStage] (les deux PNJ Pokémon qu'il
## cache). Aucune indication du Prof. Chen pendant le combat (décision de Kevin n° 9).
##
## Capture (jalon 5D, jalon-05.md §3.10) : en combat sauvage, SAC ouvre le [BattleBagPanel]
## (construit depuis le Sac et l'[ItemLibrary]) ; la Potion (jalon 6, T12) ouvre le choix du Pokémon, puis [BattleAction.heal] : l'adversaire joue ensuite ;
## « ‹ » revient aux actions sans rien consommer ; une Ball choisie est retirée du Sac [b]une
## seule fois[/b], puis le moteur joue le lancer ([BattleEvent.Kind.BALL_THROWN], secousses,
## CAUGHT ou BROKE_FREE). Sur CAUGHT, le [i]même[/i] Pokémon (PV gardés) rejoint l'équipe, ou le
## [PokemonStorage] si elle est pleine ; Pokédex daté ([method GameState.record_caught]),
## rencontre « capture » ([method GameState.stamp_meeting]), grand moment « première capture »
## (une seule fois : le starter compte comme premier Pokémon, pas comme première capture) ;
## puis la [CaptureCard] (« Nouvelle entrée Pokédex » seulement si le Pokédex est activé par
## Chen : [constant StoryFlags.POKEDEX_ACTIVATED], jalon 7) et le signal [signal pokemon_caught]
## (autosave demandé par Boot). Aucune XP, aucun soin.
##
## Changement de Pokémon (jalon 7, jalon-07.md §15.23) : ÉQUIPE (active dès que l'équipe compte
## deux Pokémon, [method BattleViews.with_team]) ouvre le [BattlePartyPanel] à la place de la
## carte du joueur ; ENVOYER → [method BattleAction.switch_to] (« Reviens, … ! », rappel,
## « En avant, … ! », la carte du nouveau arrive, puis l'adversaire joue) ; « ‹ » rend la carte
## et la grille. K.O. du Pokémon du joueur avec d'autres valides
## ([method Battle.needs_replacement]) : le même panneau, sans « ‹ », fait choisir le suivant
## ([method Battle.replace]).
##
## Combat SPECTRE (jalon 19, `jalon-19.md` §2.3, dossier 22 §6.2) : le sauvage reçoit le surnom
## « ghost_name » (« SPECTRE ») pour la durée du combat, donc tous les textes et la carte le
## nomment ainsi ; le moteur masque le reste ([GhostDisguise]). Une Ball choisie dans le Sac est
## refusée par « ghost_ball_refused » [b]avant[/b] d'être retirée du Sac, sans tour joué
## ([method Battle.refuses_balls]) ; le choix reprend.
##
## Jalon 21 (`jalon-21.md` §2.5, §2.6) : [member BattleRequest.reveal] → la silhouette du SPECTRE
## à l'entrée, « ghost_revealed », [method BattleStage.dissolve_foe], puis « C'est un {pokemon} ! »
## (SENT_OUT [member BattleEvent.revealed]) ; rien n'est masqué. Sauvage « uncatchable » : une Ball
## est refusée de la même façon, par « ball_uncatchable ».
##
## Mode auto (demande de Kevin du 2026-11-12) : réglage caché « Mode auto en combat »
## ([member auto_offered]). En combat [b]sauvage[/b] seulement (jamais un Dresseur, le Safari ni
## le SPECTRE), la HUD offre l'interrupteur AUTO. Activé : le Pokémon en jeu choisit seul ses
## capacités (son attaque la mieux notée par [BattleAI] ; une capacité de statut seulement
## faute d'attaque utile), jamais de changement, d'objet ni de fuite, et le combat se joue à
## [constant AUTO_SPEED] (animations et tenue des messages). Il s'arrête au K.O. du Pokémon du
## joueur (le choix du suivant redevient manuel), quand le joueur le coupe, et à la fin du
## combat ; il repart désactivé à chaque combat. Tant qu'il joue : aucune vibration de coup, jamais
## Destruction ni Explosion. « X apprend Y ! » et l'oubli d'une capacité
## attendent toujours le joueur. Valeurs par défaut [D] : vitesse, choix des capacités.
##
## Entrée des combats de Dresseur (dossier 05 §3, décisions de Kevin du 2026-11-02 ;
## [TrainerIntro], maquettes `reference/entree-dresseur-*-v1.png`) : la vue de combat entre sans
## Pokémon et, pendant que la caméra finit, les deux dresseurs glissent dans le décor
## ([method BattleStage.play_trainers_in]) ; un grand adversaire (bloc « card ») ajoute alors la
## séquence « VS » ([VsBanner], sur la HUD), les dresseurs visibles derrière. Chacun lance son
## Pokémon sous son message « … envoie … ! » ([method BattleStage.play_trainer_send] : gestes et
## messages se chevauchent, messages de l'ouverture tenus moins longtemps). Jamais sautée :
## aucune de ces étapes n'écoute le toucher. Combat du labo (PNJ Pokémon du monde) : même
## séquence ; les PNJ Pokémon s'effacent du monde et leurs Pokémon sortent des Balls.

## Le combat commence (verrou posé, monde figé).
signal battle_started(trainer_id: StringName)
## Un événement du journal vient d'être entièrement joué (tests, sons futurs).
signal event_played(event: BattleEvent)
## Entrée d'un combat de Dresseur : une étape commence ([enum TrainerIntro.Step]).
signal trainer_intro_step(step: TrainerIntro.Step)
## Séquence « VS » d'un grand combat : nom affiché (MAJUSCULES) et titre de l'adversaire.
signal vs_started(foe_name: String, foe_title: String)
## Le combat est terminé (verrou rendu). [param outcome] : [enum Battle.Outcome].
signal battle_finished(trainer_id: StringName, outcome: int)
## Un Pokémon sauvage vient d'être capturé et rangé (équipe, ou stockage si [param stored]) ;
## la carte de capture est sur le point de s'afficher. Boot y demande l'autosave.
signal pokemon_caught(pokemon: Pokemon, stored: bool)
## Vibration jouée ou demandée (millisecondes) : une par secousse de la Ball, puis les
## vibrations du motif de capture. Émise même sans vibration réelle (tests).
signal haptic_requested(duration_ms: int)
## Les barres du bilan de fin de combat sont arrivées (la carte attend le toucher qui ferme).
signal exp_summary_shown(summary: ExpSummary)

## Raison de blocage du joueur pendant un combat ([method Player.set_input_enabled]).
const REASON: StringName = &"battle"
const BAG_PANEL_SCENE: PackedScene = preload("res://game/ui/battle/battle_bag_panel.tscn")
const PARTY_PICKER_SCENE: PackedScene = preload("res://game/ui/bag/party_picker.tscn")
const CAPTURE_CARD_SCENE: PackedScene = preload("res://game/ui/battle/capture_card.tscn")
const PARTY_PANEL_SCENE: PackedScene = preload("res://game/ui/battle/battle_party_panel.tscn")
const SUMMARY_CARD_SCENE: PackedScene = preload("res://game/ui/battle/exp_summary_card.tscn")
## Catégorie du Sac voulue d'emblée en combat sauvage (les Balls) ; contre un dresseur : les
## soins ([method BagQuery.start_category]).
const BAG_START_CATEGORY: StringName = &"ball"
## Mode auto : facteur des durées (animations, tenue des messages) tant qu'il est activé [D].
const AUTO_SPEED: float = 0.25
## Durées multipliées (0 = instantané, tests) ; relayé à la scène et à la HUD.
var speed_scale: float = 1.0
## Réglage « Mode auto en combat » : l'interrupteur AUTO est offert en combat sauvage.
var auto_offered: bool = false
## « Confirmer certaines actions » (Paramètres, Q-18) : oublier une capacité passe par une
## question à deux cartes (OUBLIER / GARDER). Désactivé par défaut : comportement du 5C.
var confirm_forget: bool = false
## Tests seulement : composant à deux cartes de remplacement (défaut : `ChoiceCards`).
var choice_cards_script: GDScript = null
## Faux : pas de vibration réelle (haptic_requested est quand même émis) ; la HUD coupée
## (tests) coupe aussi celles de la capture.
var haptics_enabled: bool = true

var _data: PokemonData
var _trainers: TrainerLibrary
var _texts: BattleText
var _stage: BattleStage
var _hud: BattleHud
var _player: Player
var _state: Node
var _learn: MoveLearnPrompt
var _evolutions: EvolutionDirector
var _running: bool = false
## Mode auto : permis dans le combat en cours, activé, IA du joueur, tenue d'avant l'activation.
var _auto_allowed: bool = false
var _auto: bool = false
var _auto_ai: BattleAI
var _auto_hold_base: float = 1.0
var _auto_haptics_base: bool = true
var _battle: Battle
var _trainer_id: StringName = &""
var _items: ItemLibrary
var _bag_panel: BattleBagPanel
var _capture_card: CaptureCard
var _party_picker: PartyPicker
var _party_panel: BattlePartyPanel
## Pokémon sauvage du combat en cours (null contre un dresseur) et carte où il se joue.
var _wild_foe: Pokemon
## Équipes des deux camps du combat en cours (JOH6 : variante de couleur de chaque entrée).
var _side_parties: Dictionary[BattleEvent.SideId, Party] = {}
var _map_id: StringName = &""
var _haptic_busy: bool = false
## Progression du combat en cours (bilan de fin de combat).
var _summary: ExpSummary = ExpSummary.new()
## JOH0 (lien, `jalon-joh0.md` §2.7) : places de l'équipe tombées K.O. pendant le combat (une
## entrée par K.O.), lues par Boot à la fin ([method get_fainted_indices]).
var _fainted_indices: Array[int] = []
## État des pastilles d'équipe des deux camps, tenu au fil des événements joués.
var _pips := PartyPipTracker.new()
## Consigne « Maintiens une capacité pour voir sa fiche » : ce que le joueur en a déjà vu.
var _move_sheet_hint := MoveSheetHint.new()
## JOH0 (Exp ×1,5 de l'acte 1, §2.10) : `func() -> float`, multiplié aux règles du combat à la
## création du moteur. Non valide : 1,0.
var exp_bonus_source: Callable
var _summary_card: ExpSummaryCard
## J23 : moteur de la rencontre Safari en cours (null sinon ; [member _battle] reste null).
var _safari: SafariBattle
## Combat vivant (CV.0, T3) : catalogue des chorégraphies, lu une fois.
static var _fx_catalog: MoveFxCatalog
## Vue vers camp de la HUD (l'UI a son propre enum, sans lien avec BattleEvent.SideId).
const _HUD_SIDE: Dictionary[BattleEvent.SideId, BattleHud.Side] = {
	BattleEvent.SideId.PLAYER: BattleHud.Side.PLAYER,
	BattleEvent.SideId.FOE: BattleHud.Side.FOE,
}


## Branche le directeur. [param state] : l'autoload GameState en jeu, une instance neuve de
## game_state.gd en test (équipe, starter du joueur, aléatoire, Sac, Pokédex, stockage).
## [param items] : les objets connus (Sac de combat, bonus des Balls) ; null = aucune Ball ne
## peut être lancée. Les requêtes sauvages doivent porter la même bibliothèque
## ([method get_item_library]).
func setup(data: PokemonData, trainers: TrainerLibrary, texts: BattleText, stage: BattleStage,
		hud: BattleHud, player: Player, state: Node, items: ItemLibrary = null) -> void:
	_items = items
	_data = data
	_trainers = trainers
	_texts = texts
	_stage = stage
	_hud = hud
	_player = player
	_state = state
	if is_instance_valid(_hud) and not _hud.auto_toggled.is_connected(_on_auto_toggled):
		_hud.auto_toggled.connect(_on_auto_toggled)
	if is_instance_valid(_hud) \
			and not _hud.get_move_grid().details_opened.is_connected(_on_move_details_opened):
		_hud.get_move_grid().details_opened.connect(_on_move_details_opened)
	get_move_learn_prompt().setup(data, texts)


## Le déroulé « apprendre / oublier » du combat (créé au premier besoin, enfant du directeur) ;
## l'[EvolutionDirector] reçoit le même ([method EvolutionDirector.setup]).
func get_move_learn_prompt() -> MoveLearnPrompt:
	if _learn == null:
		_learn = MoveLearnPrompt.new()
		_learn.name = "MoveLearnPrompt"
		add_child(_learn)
	return _learn


## Branche les évolutions de fin de combat (null : aucune, comportement d'avant le jalon 9).
func set_evolution_director(director: EvolutionDirector) -> void:
	_evolutions = director


## Coroutine : joue le combat contre [param trainer_id] sur [param map], renvoie une
## [enum Battle.Outcome] (NONE si refusé). [param world_actors] : &"player" / &"foe" →
## identifiant du PNJ Pokémon de [param map] qui combat (cachés pendant le combat,
## facultatifs). Enveloppe (jalon 5 §3.8) : construit la [BattleRequest] d'un dresseur (camps
## bâtis depuis la [TrainerLibrary]) puis joue [method run_request] ; le combat du rival (4B)
## ne change pas.
func run(trainer_id: StringName, map: GameMap,
		world_actors: Dictionary[StringName, StringName]) -> int:
	if _running:
		push_error("BattleDirector : un combat tourne déjà")
		return Battle.Outcome.NONE
	var trainer := _trainers.get_trainer(trainer_id) if _trainers != null else null
	if trainer == null:
		push_error("BattleDirector : dresseur inconnu « %s »" % trainer_id)
		return Battle.Outcome.NONE
	var party := _state.party as Party
	if party == null or party.first_able() == null:
		push_error("BattleDirector : aucun Pokémon valide dans l'équipe du joueur")
		return Battle.Outcome.NONE
	# Camps du dresseur : l'équipe issue de son starter (consomme l'aléatoire avant le combat,
	# comme au 4B). La requête porte ensuite ces camps et les règles « dresseur ».
	var rng := _state.rng as GameRng
	var foes := _trainers.build_team(trainer_id, _state.starter_species, rng)
	var request := BattleRequest.trainer_battle(trainer, foes, world_actors, _items)
	return await run_request(request, map)


## Coroutine : joue le combat décrit par [param request] sur [param map] (jalon 5 §3.8) et
## renvoie une [enum Battle.Outcome] (NONE si refusé). Sauvage ([method BattleRequest.wild]) ou
## dresseur ([method BattleRequest.trainer_battle]) : même déroulé (entrée, moteur, boucle de
## tours, sortie), seules changent l'entrée en scène (intro sauvage dans le décor / entrée du
## dresseur avec ses PNJ), les actions proposées (FUITE active en sauvage) et la conclusion (le
## soin du dresseur ; un sauvage n'est jamais soigné ici — la défaite et le soin passent par
## l'[EncounterDirector], §3.11).
func run_request(request: BattleRequest, map: GameMap) -> int:
	if _running:
		push_error("BattleDirector : un combat tourne déjà")
		return Battle.Outcome.NONE
	var foe: Pokemon = request.foe_party.get_lead() if request != null \
		and request.foe_party != null else null
	if foe == null:
		push_error("BattleDirector.run_request : équipe adverse vide")
		return Battle.Outcome.NONE
	if request.is_safari():
		# J23 : rencontre Safari, son propre moteur et sa propre boucle (aucun Pokémon allié).
		return await _run_safari(request, map, foe)
	var party := _state.party as Party
	if party == null or party.first_able() == null:
		push_error("BattleDirector.run_request : aucun Pokémon valide dans l'équipe du joueur")
		return Battle.Outcome.NONE
	var wild := request.is_wild()
	var trainer := request.trainer
	if request.rules != null and request.rules.ghost and _texts != null:
		# SPECTRE : le seul nom que le combat connaîtra (textes, carte).
		foe.nickname = _texts.get_template(&"ghost_name")
	_running = true
	_summary = ExpSummary.new()
	_fainted_indices.clear()
	_wild_foe = foe if wild else null
	_side_parties = {BattleEvent.SideId.PLAYER: party, BattleEvent.SideId.FOE: request.foe_party}
	if is_instance_valid(_stage):
		_stage.set_variant(BattleEvent.SideId.FOE, foe.variant)
		var lead := party.first_able()
		_stage.set_variant(BattleEvent.SideId.PLAYER, lead.variant if lead != null else &"")
	_map_id = map.map_id if is_instance_valid(map) else &""
	_trainer_id = trainer.id if trainer != null else &""
	if is_instance_valid(_player):
		_player.set_input_enabled(false, REASON)
	battle_started.emit(_trainer_id)
	_relay_speed()
	# Camps : le joueur avec son équipe, l'adversaire avec l'équipe de la requête (le sauvage
	# tiré, ou l'équipe du dresseur). Le moteur reçoit les règles (fuite en sauvage).
	var rng := _state.rng as GameRng
	var foe_ai := trainer.make_ai() if trainer != null else null
	var foe_side := BattleSide.new(request.foe_party, false, request.foe_name, foe_ai)
	var player_side := BattleSide.new(party, true)
	# Lot 32P : le Multi Exp agit tant qu'il est dans le Sac.
	if request.rules != null and _state.get(&"bag") is Bag:
		request.rules.exp_all = (_state.get(&"bag") as Bag).has(ExpCalc.EXP_ALL_ITEM)
	# JOH0 (JH-13) : bonus d'XP de l'acte 1 du Chapitre Johto, par-dessus les règles.
	if request.rules != null and exp_bonus_source.is_valid():
		request.rules.exp_multiplier *= float(exp_bonus_source.call())
	# Costumes (CO-13, CO-14) : Entraînement et Traqueur, en sauvage hors Safari.
	if request.rules != null and request.rules.wild and not request.rules.safari:
		request.rules.exp_multiplier *= CostumeCatalog.worn_effect(_state,
			CostumeCatalog.EFFECT_WILD_EXP, 1.0)
		request.rules.capture_multiplier = CostumeCatalog.worn_effect(_state,
			CostumeCatalog.EFFECT_CAPTURE, 1.0)
	_battle = Battle.new(player_side, foe_side, _data, rng, request.rules)
	# Le moteur choisit qui entre (premier Pokémon non K.O., pas forcément le premier de
	# l'équipe) : l'entrée en scène suit ses événements SENT_OUT, jamais une supposition.
	var opening := _battle.start()
	var player_species := _sent_out_species(opening, BattleEvent.SideId.PLAYER)
	var foe_species := _sent_out_species(opening, BattleEvent.SideId.FOE)
	# Jalon 21 (§2.5) : révélation du Scope Sylphe (sauvage seulement, jamais en SPECTRE).
	var reveal := wild and request.reveal
	var intro: TrainerIntro = null
	if reveal:
		for event: BattleEvent in opening:
			if event.kind == BattleEvent.Kind.SENT_OUT and event.side == BattleEvent.SideId.FOE:
				event.revealed = true
	_warm_up_move_fx([party, request.foe_party] as Array[Party])
	# Entrée (~1 s, jamais d'écran noir) : intro sauvage dans le décor (herbe, partenaire qui
	# entre en courant) ou entrée du dresseur (PNJ Pokémon du monde cachés, sprites de combat).
	var camera := _player.get_camera() if is_instance_valid(_player) else null
	if is_instance_valid(_stage) and camera != null:
		_stage.set_frame(map.get_battle_arena_rect(), Rect2(map.get_pixel_rect()))
		# Décor peint du lieu (CB.3) : la carte et la case du déclenchement.
		_stage.set_place(map.map_id, request.origin_cell if wild else _player.get_cell(),
			_is_surfing(), wild,
			&"" if wild else TrainerIntroCatalog.shared().class_of(request.trainer))
		if wild:
			var origin_world := Grid.cell_to_world(request.origin_cell)
			# Jalon 21 : la silhouette du SPECTRE d'abord, puis la révélation.
			await _stage.play_wild_intro(camera,
				GhostDisguise.SPECIES if reveal else foe_species, origin_world,
				BattleStage.LEGENDARY_INTRO_SLOWDOWN if request.legendary_intro else 1.0)
			if reveal:
				await _play_reveal(foe_species)
			await _stage.play_partner_enter(player_species)
		else:
			var player_npc := _npc(map, request.world_actors.get(&"player", &""))
			var foe_npc := _npc(map, request.world_actors.get(&"foe", &""))
			intro = trainer_intro(request)
			_watch_intro()
			# La caméra rejoint le décor ; les dresseurs entrent avant qu'elle ait fini, puis le
			# « VS » d'un grand combat se pose sur eux. Les Pokémon (PNJ du monde compris)
			# sortiront des Balls.
			_stage.enter(camera, player_npc, foe_npc, player_species, foe_species, [], true)
			await _wait(intro.get_catalog().duration("trainers_delay"))
			await _stage.play_trainers_in(intro)
			if _stage.is_entering():
				await _stage.entered
			if intro.grand:
				await _play_vs(intro)
	elif reveal:
		await _play_reveal(foe_species)
	_pips.reset(party, null if wild else request.foe_party)
	_sync_pips()
	# Déroulé du moteur : présentation des camps, puis la boucle de tours. Entrée de Dresseur :
	# messages de l'ouverture tenus moins longtemps, sous les gestes des dresseurs.
	var hold_scale := _hud.message_hold_scale if is_instance_valid(_hud) else 1.0
	if intro != null and is_instance_valid(_hud):
		_hud.message_hold_scale = hold_scale * intro.get_catalog().message_hold_scale
	await _play_events(opening, trainer)
	if intro != null and is_instance_valid(_hud):
		_hud.message_hold_scale = hold_scale
	var actions := BattleViews.with_team(BattleViews.WILD_BATTLE_ACTIONS if wild
		else BattleViews.trainer_actions(trainer), party.size())
	var can_flee := request.rules != null and request.rules.can_flee
	# Mode auto : offert en combat sauvage seulement, jamais contre le SPECTRE.
	_auto_allowed = auto_offered and wild and not (request.rules != null and request.rules.ghost)
	_auto_ai = null
	if is_instance_valid(_hud):
		_hud.offer_auto(_auto_allowed)
	while _battle.get_state() in [Battle.State.CHOOSING, Battle.State.REPLACING]:
		# K.O. du Pokémon du joueur : il choisit le suivant (pas de retour, pas de fuite).
		if _battle.needs_replacement():
			# Le mode auto s'arrête avec le Pokémon qui le jouait.
			_set_auto(false)
			await _play_events(_battle.replace(await _choose_party(true)), trainer)
			continue
		# Patience (CT34, jalon 11) : tours 2 et 3 imposés, le joueur ne choisit rien.
		var locked := _battle.get_locked_move()
		var action := BattleAction.move(locked) if locked != Battle.NO_LOCK \
			else await _choose_action(actions, can_flee)
		if _battle.get_state() != Battle.State.CHOOSING:
			break
		# Une Ball ou une Potion quitte le Sac une seule fois, avant d'être jouée.
		if action.kind == BattleAction.Kind.ITEM and not _spend_item(action):
			continue
		await _play_events(_battle.submit(action), trainer)
	_set_auto(false)
	_auto_allowed = false
	if is_instance_valid(_hud):
		_hud.offer_auto(false)
	# Fin : l'argent gagné (dresseur vaincu : « Tu remportes 280 ₽. », versé à GameState ; jamais
	# rien de retiré), sortie de la vue, puis le soin éventuel du dresseur (les deux Pokémon,
	# l'équipe du rival n'est pas gardée). Sauvage : aucun soin, aucun argent de Dresseur.
	# Jackpot (jalon 15) : « Tu ramasses … » après l'argent du Dresseur, sauvage compris.
	var outcome := _battle.get_outcome()
	var last_level := 0
	if trainer != null:
		var foes := request.foe_party
		last_level = foes.get_at(foes.size() - 1).level if foes.size() > 0 else 0
	var conclusion := BattleConclusion.resolve(trainer, outcome, last_level,
		_battle.get_pay_day_coins(),
		CostumeCatalog.worn_effect(_state, CostumeCatalog.EFFECT_PRIZE, 1.0))
	if conclusion.prize_money > 0:
		if is_instance_valid(_hud) and _texts != null:
			await _hud.show_message(_texts.prize_line(conclusion.prize_money))
		_state.add_money(conclusion.prize_money)
	if conclusion.pay_day_money > 0:
		if is_instance_valid(_hud) and _texts != null:
			await _hud.show_message(_texts.coins_line(conclusion.pay_day_money))
		_state.add_money(conclusion.pay_day_money)
	# Bilan de fin de combat (demande n° 1) : victoire ou capture seulement (décision de Kevin
	# du 2026-10-06 : rien après une défaite). Les capacités ont été annoncées au K.O.
	await _play_progress(outcome)
	# Évolutions (jalon 9) : après le bilan, avant la sortie de la vue ; verrou gardé.
	await _play_evolutions(outcome, party)
	if is_instance_valid(_hud):
		await _hud.hide_all()
	if is_instance_valid(_stage) and _stage.is_active():
		await _stage.exit()
	_free_panels()
	if conclusion.heal_party:
		party.heal_all()
	_running = false
	_battle = null
	_wild_foe = null
	if is_instance_valid(_player):
		_player.set_input_enabled(true, REASON)
	battle_finished.emit(_trainer_id, outcome)
	return outcome


## Coroutine (jalon 21, `jalon-21.md` §2.5) : « Le Scope Sylphe révèle l'identité du SPECTRE ! »
## sur la silhouette, puis le fondu vers [param species] ([method BattleStage.dissolve_foe]).
## « C'est un {pokemon} ! » vient ensuite, par le SENT_OUT marqué [member BattleEvent.revealed].
func _play_reveal(species: StringName) -> void:
	if is_instance_valid(_hud) and _texts != null:
		await _hud.show_message(_texts.get_template(&"ghost_revealed"))
	if is_instance_valid(_stage) and _stage.is_active():
		await _stage.dissolve_foe(species)


## Coroutine : combat sauvage contre [param encounter] sur [param map], lancé hors des
## herbes (étape de scène « combat sauvage », jalon 19) ; [param origin] : la case d'où part
## l'intro. Combat SPECTRE si [member WildEncounter.ghost]. Renvoie une [enum Battle.Outcome]
## (NONE si refusé). Le Pokédex, la défaite et le réveil restent à l'appelant.
func run_wild(encounter: WildEncounter, map: GameMap, origin: Vector2i) -> int:
	if encounter == null or _state == null:
		push_error("BattleDirector.run_wild : rencontre ou état absent")
		return Battle.Outcome.NONE
	var request := BattleRequest.wild(encounter, _data, _state.rng as GameRng, origin, _items)
	return await run_request(request, map)


func is_running() -> bool:
	return _running


## Espèce du sauvage du combat en cours ; "" contre un Dresseur ou hors combat.
func get_wild_species() -> StringName:
	return _wild_foe.species_id if _wild_foe != null else &""


## Combat en cours (null hors combat), pour les tests.
func get_battle() -> Battle:
	return _battle


## Objets connus du combat (null = aucune Ball ne peut être lancée) : la bibliothèque que les
## requêtes sauvages passent à [method BattleRequest.wild].
func get_item_library() -> ItemLibrary:
	return _items


## Le Sac de combat, tant qu'il existe (ouvert pendant un choix, tests) ; null sinon.
func get_bag_panel() -> BattleBagPanel:
	return _bag_panel if is_instance_valid(_bag_panel) else null


## La carte de capture, tant qu'elle existe (tests) ; null sinon.
func get_capture_card() -> CaptureCard:
	return _capture_card if is_instance_valid(_capture_card) else null


## Le choix du Pokémon, tant qu'il existe (tests) ; null sinon.
func get_party_picker() -> PartyPicker:
	return _party_picker if is_instance_valid(_party_picker) else null


## Le panneau ÉQUIPE, tant qu'il existe (ouvert pendant un choix, tests) ; null sinon.
func get_party_panel() -> BattlePartyPanel:
	return _party_panel if is_instance_valid(_party_panel) else null


## Le bilan de fin de combat, tant qu'il existe (tests) ; null sinon.
func get_summary_card() -> ExpSummaryCard:
	return _summary_card if is_instance_valid(_summary_card) else null


## Progression notée pendant le combat en cours (ou le dernier), pour les tests.
## JOH0 : places de l'équipe tombées K.O. pendant le dernier combat (une par K.O.).
func get_fainted_indices() -> Array[int]:
	return _fainted_indices.duplicate()


func get_exp_summary() -> ExpSummary:
	return _summary


## Retour (Android, relayé par Boot) : pendant une évolution, il revient à l'écran d'évolution
## (ARRÊTER pendant la transformation, [method EvolutionDirector.handle_back]) ; sinon il ferme
## le bilan de fin de combat s'il est affiché. Vrai si le geste a servi.
func handle_back() -> bool:
	if _evolutions != null and _evolutions.is_playing():
		return _evolutions.handle_back()
	return is_instance_valid(_summary_card) and _summary_card.handle_back()


## Le panneau d'oubli, tant qu'il existe (ouvert pendant une offre, tests) ; null sinon.
func get_forget_panel() -> MoveForgetPanel:
	return _learn.get_forget_panel() if _learn != null else null


# --- Boucle de choix ------------------------------------------------------------------

## Coroutine : propose [param actions] (grille), attend le choix du joueur, renvoie l'action à
## soumettre. ATTAQUER sans PP → Lutte directement (règle des jeux) ; sinon les capacités,
## « ‹ » revient (la capacité bloquée par Entrave est grisée, inerte). FUITE (si
## [param can_flee], sauvage) → une action de fuite ([BattleAction.run]) ; piégé : « Impossible de
## fuir ! » dans le bandeau, sans rien soumettre, puis la grille revient.
## SAC (si la grille le permet et qu'une Ball ou un soin est utilisable) → le Sac de combat :
## une Ball choisie → [BattleAction.ball], un soin → [BattleAction.heal] ; « ‹ » revient ici
## sans rien consommer. ÉQUIPE (si la grille le permet) → le panneau ÉQUIPE : ENVOYER →
## [BattleAction.switch_to] ; « ‹ » revient ici.
func _choose_action(actions: Dictionary[StringName, bool], can_flee: bool) -> BattleAction:
	while true:
		# Mode auto (déjà activé, ou activé pendant ce choix) : le Pokémon en jeu joue seul.
		if _auto:
			return _auto_action()
		_hud.show_actions(actions)
		var action: StringName = await _hud.action_selected
		if _auto:
			return _auto_action()
		if action == ActionGrid.RUN and can_flee:
			# Piégé (jalon 12) : « Impossible de fuir ! », rien n'est soumis, aucun tour perdu.
			if _battle.is_player_trapped():
				await _hud.show_message(_texts.get_template(&"flee_failed") if _texts != null
					else "")
				continue
			return BattleAction.run()
		if action == ActionGrid.BAG and actions.get(ActionGrid.BAG, false) \
				and (_battle.can_use_balls() or _battle.can_use_heal_items()
					or _battle.can_use_key_items()):
			var chosen := await _choose_item()
			if chosen == null:
				continue
			if chosen.kind == BattleAction.Kind.KEY_ITEM and not _battle.flute_has_effect():
				# Poké Flûte sans dormeur (dossier 24 §8, L-9) : aucun tour pris.
				if _texts != null:
					await _hud.show_message(_texts.get_template(&"flute_no_effect"))
					await _hud.show_message(_texts.get_template(&"flute_no_effect_2"))
				_show_own_card()
				continue
			if chosen.kind == BattleAction.Kind.KEY_ITEM:
				# Le Sac a caché la carte du joueur ; aucun beat de la Flûte ne la ramène (QA S21).
				_show_own_card()
				return chosen
			var chosen_item := _items.get_item(chosen.item_id) if _items != null else null
			if chosen.kind == BattleAction.Kind.ITEM and not chosen.is_heal() \
					and chosen_item != null and chosen_item.category == ItemData.Category.BALL \
					and _battle.refuses_balls():
				# SPECTRE (K-8) : refusée avant le lancer, rien n'est retiré, aucun tour joué.
				# Jalon 21 : même refus pour un sauvage « uncatchable » (Ossatueur), son texte.
				var rules := _battle.get_rules()
				var refusal := &"ghost_ball_refused" if rules != null and rules.ghost \
					else &"ball_uncatchable"
				await _hud.show_message(_texts.get_template(refusal) if _texts != null else "")
				_show_own_card()
				continue
			return chosen
		if action == ActionGrid.TEAM and actions.get(ActionGrid.TEAM, false):
			var index := await _choose_party(false)
			if index < 0:
				continue
			return BattleAction.switch_to(index)
		if action != ActionGrid.ATTACK:
			# ÉQUIPE (et SAC / FUITE contre un dresseur) : atténués et muets, mais on ne bloque
			# pas si un signal arrive.
			continue
		var usable := _battle.get_usable_moves()
		if usable.is_empty():
			return BattleAction.move(BattleAction.STRUGGLE)
		_hud.show_moves(BattleViews.player_moves(_battle, _data, _texts,
			CostumeCatalog.worn_effect(_state, CostumeCatalog.EFFECT_MOVE_HINT) > 0.0),
			_take_move_sheet_hint())
		var index := await _await_move_or_back()
		if index < 0:
			continue
		var chosen_move := BattleAction.move(index)
		# Relais (Johto, lot 3b) : le joueur choisit qui le reçoit (« ‹ » : retour aux actions).
		if _passes_baton(index):
			chosen_move.target = await _choose_party(false, true)
			if chosen_move.target < 0:
				continue
		return chosen_move
	return BattleAction.move(BattleAction.STRUGGLE)


## Vrai si la capacité [param index] du Pokémon en jeu est Relais et qu'un équipier peut le
## recevoir (sinon elle échoue d'elle-même, sans choix à faire).
func _passes_baton(index: int) -> bool:
	var own := _battle.get_player_side()
	if index < 0 or index >= own.active.moves.size():
		return false
	var move := _data.get_move(own.active.moves[index].move_id)
	if move == null or move.effect_of(MoveEffect.Kind.BATON_PASS) == null:
		return false
	for i: int in own.party.size():
		if _battle.check_switch(i) == Battle.SwitchCheck.OK:
			return true
	return false


## Coroutine : ouvre le Sac de combat et attend un objet : une Ball ([BattleAction.ball]), ou un
## soin puis le Pokémon à soigner ([BattleAction.heal]) ; « ‹ » du Sac renvoie null (la carte
## du joueur revient), « ‹ » du choix du Pokémon rouvre le Sac. Rien n'est consommé ici.
func _choose_item() -> BattleAction:
	var panel := _ensure_bag_panel()
	_hud.hide_card(BattleHud.Side.PLAYER)
	await _hud.hide_zone()
	while true:
		var context := _battle.item_context()
		var entries := BattleViews.bag_entries(_state.bag, _items, context)
		panel.show_bag(entries, BagQuery.start_category(context, BAG_START_CATEGORY,
			BagQuery.categories(entries)))
		var answer: Array = await _first_of(panel.item_chosen, panel.back_requested)
		while panel.is_sliding():
			await get_tree().process_frame
		if answer[0] == 1:
			_show_own_card()
			return null
		var id := StringName(answer[1])
		var item := _items.get_item(id) if _items != null else null
		if item != null and item.has_battle_use():
			return BattleAction.use_item(id)
		if item != null and item.has_key_use():
			return BattleAction.key_item(id)
		if item == null or not item.targets_pokemon():
			return BattleAction.ball(id)
		var index := await _choose_target(item)
		if index >= 0:
			return BattleAction.heal(id, index)
	return null


## Coroutine : le panneau ÉQUIPE à la place de la carte du joueur ; renvoie la place du Pokémon
## à envoyer, ou −1 (« ‹ » : la carte du joueur revient). [param forced] : remplacement après un
## K.O. (pas de « ‹ », titre « Qui envoyer au combat ? »). [param baton_pass] : le Pokémon qui
## reçoit le Relais (Johto, lot 3b : piège et Regard Noir n'empêchent rien).
func _choose_party(forced: bool, baton_pass: bool = false) -> int:
	var panel := _ensure_party_panel()
	_hud.hide_card(BattleHud.Side.PLAYER)
	await _hud.hide_zone()
	var prompt := _texts.get_template(&"replace_prompt") if _texts != null else ""
	panel.show_party(BattleViews.party(_battle, _data, _texts, baton_pass), forced, prompt)
	var answer: Array = await _first_of(panel.pokemon_chosen, panel.back_requested)
	while panel.is_sliding():
		await get_tree().process_frame
	if answer[0] == 1:
		_show_own_card()
		return -1
	return int(answer[1])


## Coroutine : le choix du Pokémon pour [param item] ; son index dans l'équipe, ou −1 (« ‹ »).
func _choose_target(item: ItemData) -> int:
	var picker := _ensure_party_picker()
	picker.show_targets(BagQuery.targets(_state.party, _state.bag, item,
		_battle.item_context(), _data))
	picker.slide_in()
	var answer: Array = await _first_of(picker.target_chosen, picker.back_requested)
	picker.slide_out()
	while picker.is_sliding():
		await get_tree().process_frame
	return int(answer[1]) if answer[0] == 0 else -1


## Retire l'objet de [param action] du Sac, une seule fois ; faux, et rien ne change, si
## l'action n'est pas permise, si le Sac n'en a plus ou (soin) si le Pokémon le refuse.
func _spend_item(action: BattleAction) -> bool:
	var allowed := _battle.is_legal(action)
	if allowed and action.is_heal():
		var item := _items.get_item(action.item_id) if _items != null else null
		allowed = ItemUse.check(_state.bag, item, (_state.party as Party).get_at(action.target),
			_battle.item_context()) == ItemUse.Check.OK
	if not allowed or not _state.bag.remove(action.item_id):
		push_error("BattleDirector : objet « %s » refusé" % action.item_id)
		return false
	return true


## La carte du joueur et ses pastilles reviennent (après le Sac ou le lancer).
func _show_own_card() -> void:
	if not is_instance_valid(_hud) or _safari != null:
		return
	_hud.get_card(BattleHud.Side.PLAYER).slide_in()
	_hud.get_party_pips().slide_in()


## Coroutine : attend une capacité choisie (index) ou un retour à la grille (−1).
func _await_move_or_back() -> int:
	while true:
		var result: Array = await _first_of(_hud.move_selected, _hud.back_requested)
		if result[0] == 1:
			return -1
		return int(result[1])
	return -1


## Coroutine : attend le premier des deux signaux. Renvoie [index (0/1), valeur].
func _first_of(a: Signal, b: Signal) -> Array:
	var box: Array = []
	var on_a := func(value: Variant = null) -> void:
		if box.is_empty():
			box.append([0, value])
	var on_b := func(value: Variant = null) -> void:
		if box.is_empty():
			box.append([1, value])
	a.connect(on_a)
	b.connect(on_b)
	while box.is_empty():
		await get_tree().process_frame
	a.disconnect(on_a)
	b.disconnect(on_b)
	return box[0]


# --- Lecture du journal ---------------------------------------------------------------

## Coroutine : joue chaque événement de [param events] à la suite, temps par temps.
func _play_events(events: Array[BattleEvent], trainer: TrainerData) -> void:
	for index: int in events.size():
		var event := events[index]
		_summary.add(event)
		if event.kind == BattleEvent.Kind.FAINTED and event.side == BattleEvent.SideId.PLAYER \
				and event.party_index >= 0:
			_fainted_indices.append(event.party_index)
		if event.kind == BattleEvent.Kind.STATS_RESET and is_instance_valid(_hud):
			# Buée Noire : les crans des deux Pokémon reviennent à zéro, leurs puces partent.
			_hud.clear_stat_stages(BattleHud.Side.PLAYER)
			_hud.clear_stat_stages(BattleHud.Side.FOE)
		for beat: BattleBeat in BattlePlayback.beats(event, _texts, _data, trainer):
			# « X apprend Y ! » (juste après le K.O. adverse) attend un toucher.
			beat.wait_touch = event.kind == BattleEvent.Kind.MOVE_LEARNED
			if beat.kind == BattleBeat.Kind.MOVE:
				beat.fx_plan = _move_fx_plan(events, index)
			await _play_beat(beat)
			# Pastilles d'équipe : dès le geste (chute, étiquette), sans attendre la phrase.
			if beat.kind != BattleBeat.Kind.MESSAGE:
				_track_pips(event)
		_track_pips(event)
		_log_progress(event)
		event_played.emit(event)
	if is_instance_valid(_stage):
		await _stage.finish_move_fx()


## Chorégraphie du MOVE_USED en [param index] (Combat vivant, §2.4), d'après son issue lue dans
## le journal ; null pour un autre événement (Patience) ou une attaque inconnue. Métronome : sa
## propre chorégraphie (une posture), puis celle de l'attaque lancée à son MOVE_USED.
func _move_fx_plan(events: Array[BattleEvent], index: int) -> MoveFxPlan:
	var outcome := MoveFxOutcome.read(events, index)
	if outcome == null or not is_instance_valid(_stage):
		return null
	var move := _data.get_move(outcome.move_id)
	if move == null:
		return null
	if outcome.result == MoveFxOutcome.Result.CALLED:
		# Rien ne part de Métronome lui-même : la posture, sans impact.
		outcome.result = MoveFxOutcome.Result.FAILED
	if _fx_catalog == null:
		_fx_catalog = MoveFxCatalog.load_dir()
	var category := StringName(MoveData.CATEGORY_NAMES.find_key(move.category))
	var entry := _fx_catalog.entry(move.id, move.type, category)
	return MoveFxPlan.build(_fx_catalog, entry, move, outcome, _stage.move_fx_mode(),
		_stage.reduce_flashes)


## RP-263 : prépare, pendant l'entrée en combat, les effets des attaques connues de
## [param parties] (catalogue lu, éléments de rendu dessinés une fois, [MoveFxWarmup]).
## Rend le nombre d'éléments dessinés (tests).
func _warm_up_move_fx(parties: Array[Party]) -> int:
	if not is_instance_valid(_stage) or not MoveFxPlayer.warmup_enabled:
		return 0
	if _fx_catalog == null:
		_fx_catalog = MoveFxCatalog.load_dir()
	return _stage.warm_up_move_fx(MoveFxWarmup.plans_for(_fx_catalog, _data, parties,
		_stage.move_fx_mode()))


## Journal de QA (builds debug seulement) : chaque gain d'XP et montée de niveau, lisibles
## dans `logcat -s godot` même quand les messages défilent trop vite pour une capture.
static func _log_progress(event: BattleEvent) -> void:
	if not OS.is_debug_build():
		return
	match event.kind:
		BattleEvent.Kind.EXP_GAINED:
			# Une ligne par gain : les tranches suivantes d'une montée de plusieurs niveaux
			# (amount = 0) ne sont pas un nouveau gain.
			if event.amount > 0:
				print("[qa] XP : %s (équipe %d) +%d" % [event.pokemon_name, event.party_index,
					event.amount])
		BattleEvent.Kind.LEVEL_UP:
			print("[qa] niveau : %s (équipe %d) → N%d" % [event.pokemon_name,
				event.party_index, event.level])


## Coroutine : joue un temps ([BattleBeat]) sur la scène et la HUD, et attend sa fin.
func _play_beat(beat: BattleBeat) -> void:
	var side: BattleHud.Side = _HUD_SIDE[beat.side]
	# Combat vivant : la fin d'une chorégraphie se joue sous les messages et sous le coup qu'elle
	# porte ; tout autre temps de la scène l'attend.
	if beat.kind != BattleBeat.Kind.MESSAGE and is_instance_valid(_stage) \
			and not (beat.kind == BattleBeat.Kind.DAMAGE and _stage.is_move_fx_hitting(beat.side)):
		await _stage.finish_move_fx()
	match beat.kind:
		BattleBeat.Kind.MESSAGE:
			if beat.event != null and beat.event.kind == BattleEvent.Kind.RECHARGING \
					and is_instance_valid(_stage):
				# Combat vivant (`recharge`) : le lanceur halète pendant « … doit se reposer ! ».
				_stage.play_panting(beat.side)
			if beat.event != null and beat.event.kind == BattleEvent.Kind.SENT_OUT \
					and is_instance_valid(_stage) and _stage.has_trainer_send(beat.side):
				# Entrée de Dresseur : le lancer part sous « … envoie … ! » (pas attendu ici).
				_stage.play_trainer_send(beat.side, beat.event.species_id)
			if is_instance_valid(_hud):
				await _hud.show_message(beat.text, beat.wait_touch)
		BattleBeat.Kind.SEND_OUT:
			if is_instance_valid(_stage):
				_stage.set_variant(beat.side, _variant_of(beat.side, beat.event.party_index))
				if _stage.has_trainer_send(beat.side):
					# Entrée du combat de Dresseur : son dresseur le lance, puis s'efface.
					await _stage.play_trainer_send(beat.side, beat.event.species_id)
				else:
					# Lancer parti sous le message : il finit, puis la carte arrive.
					await _stage.wait_trainer_send(beat.side)
					_stage.show_pokemon(beat.side, beat.event.species_id)
				_stage.set_status(beat.side, beat.event.status)
			if is_instance_valid(_hud):
				# Un Pokémon qui entre n'a aucun cran : les puces du précédent s'en vont.
				_hud.clear_stat_stages(side)
				_hud.set_card(side, _card_view(beat.event))
			# Il est entièrement là avant la suite (l'attaque adverse après un changement).
			if is_instance_valid(_stage):
				await _stage.wait_appear(beat.side)
		BattleBeat.Kind.MOVE:
			if is_instance_valid(_stage) and beat.fx_plan != null:
				await _stage.play_move_fx(beat.side, beat.fx_plan)
			elif is_instance_valid(_stage):
				await _stage.play_move(beat.side, beat.category)
		BattleBeat.Kind.DAMAGE:
			var big := beat.is_big_hit(UiTokens.HP_BIG_HIT)
			if is_instance_valid(_stage) and _stage.is_move_fx_hitting(beat.side):
				await _stage.wait_move_fx_impact()
			if is_instance_valid(_stage):
				_stage.play_hit(beat.side, beat.event.critical)
			if is_instance_valid(_hud):
				_hud.play_hit(side, beat.event.critical, big)
				await _hud.animate_hp(side, beat.event.hp, beat.event.max_hp, big)
		BattleBeat.Kind.STAT:
			if is_instance_valid(_stage):
				await _stage.play_stat(beat.side, beat.event.stages > 0)
			# La carte garde la trace du cran (« ATT ▲2 ») jusqu'au retour à zéro ou au rappel.
			if is_instance_valid(_hud):
				_hud.set_stat_stage(side, beat.event.stat, BattleViews.stage_label(
					beat.event.stat, _texts), beat.event.stage)
		BattleBeat.Kind.FAINT:
			if is_instance_valid(_stage):
				await _stage.play_faint(beat.side)
			if is_instance_valid(_hud):
				_hud.hide_card(side)
		BattleBeat.Kind.EXP:
			# Rien à l'écran : le bilan de fin de combat est l'unique lieu de la progression.
			pass
		BattleBeat.Kind.LEVEL:
			# La carte garde l'ancien niveau et ses PV max jusqu'à la fin du bilan, qui est
			# l'unique lieu de la progression (pas de spoiler pendant « X est K.O. ! »).
			pass
		BattleBeat.Kind.DRAIN:
			if is_instance_valid(_hud):
				await _play_drain(beat.event)
		BattleBeat.Kind.POISON:
			await _play_poison(beat.event)
		BattleBeat.Kind.STATUS_TAG:
			_play_status_tag(beat.event)
		BattleBeat.Kind.CONFUSION:
			if is_instance_valid(_stage):
				await _stage.play_confusion(beat.side)
		BattleBeat.Kind.FORGET:
			await _offer_forget(beat.event)
		BattleBeat.Kind.THROW:
			await _play_throw(beat.event)
		BattleBeat.Kind.SHAKE:
			_vibrate()
			if is_instance_valid(_stage):
				await _stage.play_ball_shake()
		BattleBeat.Kind.CATCH:
			await _play_catch(beat.event)
		BattleBeat.Kind.HEAL:
			# Le Sac a caché la carte du joueur : elle revient dès le soin, quel que soit le
			# Pokémon soigné. La barre ne bouge que si c'est celui en jeu.
			if is_instance_valid(_hud):
				_show_own_card()
			if is_instance_valid(_hud) and _is_in_play(beat.event):
				await _hud.animate_hp(side, beat.event.hp, beat.event.max_hp, false)
		BattleBeat.Kind.BURROW:
			if is_instance_valid(_stage):
				await _stage.play_burrow(beat.side)
		BattleBeat.Kind.SURFACE:
			if is_instance_valid(_stage):
				await _stage.play_surface(beat.side)
		BattleBeat.Kind.VANISH:
			if is_instance_valid(_stage):
				await _stage.play_vanish(beat.side)
		BattleBeat.Kind.WITHDRAW:
			# Joueur : la carte est déjà sortie (panneau ÉQUIPE). Adversaire (jalon 13, IA qui
			# change) : sa carte sort ici. Le SEND_OUT suivant ramène la nouvelle.
			if is_instance_valid(_hud):
				_hud.hide_card(side)
			if is_instance_valid(_stage):
				await _stage.play_withdraw(beat.side)
		BattleBeat.Kind.TRANSFORM:
			# Morphing (Johto, lot 3b) : le Pokémon prend l'image de l'espèce imitée.
			if is_instance_valid(_stage):
				_stage.show_pokemon(beat.side, beat.event.species_id)
				await _stage.wait_appear(beat.side)
		BattleBeat.Kind.HP:
			# Jalon 12 : drain d'une attaque, Repos (la barre seule, sans coup).
			if is_instance_valid(_hud):
				await _hud.animate_hp(side, beat.event.hp, beat.event.max_hp, false)
		BattleBeat.Kind.RELEASE:
			if is_instance_valid(_stage):
				await _stage.play_break_free()
			if is_instance_valid(_hud):
				_hud.set_card(BattleHud.Side.FOE, _card_view(beat.event))
				_show_own_card()


# --- Bilan de fin de combat (demande n° 1) ---------------------------------------------

## Coroutine : après la dernière phrase du combat, le bilan (si de l'XP a été gagnée).
## Seulement après une victoire ou une capture ([method shows_progress]) : après une défaite (ou
## une fuite), l'XP et les niveaux restent acquis (le moteur les a déjà appliqués) mais rien
## n'est montré. Les capacités, elles, ont déjà été annoncées au K.O. qui les a apprises.
func _play_progress(outcome: Battle.Outcome) -> void:
	if not shows_progress(outcome):
		return
	if not _summary.is_empty() and is_instance_valid(_hud) and _texts != null:
		await _hud.hide_all()
		await _show_summary()


## Le bilan n'est montré qu'après une victoire ou une capture (décision de Kevin du
## 2026-10-06 ; fuite : défaut, rien non plus).
static func shows_progress(outcome: Battle.Outcome) -> bool:
	return outcome == Battle.Outcome.WIN or outcome == Battle.Outcome.CAUGHT


## Coroutine : les évolutions de fin de combat (jalon-09.md §2.3.1) — victoire ou capture
## seulement ([method shows_progress]), les Pokémon qui ont gagné au moins un niveau dans ce
## combat (bilan), debout, une évolution chacun. Rien sans [EvolutionDirector].
func _play_evolutions(outcome: Battle.Outcome, party: Party) -> void:
	if _evolutions == null or not shows_progress(outcome):
		return
	var found := Evolution.candidates(party, _summary.leveled_indices(), _data)
	if found.is_empty():
		return
	_sync_learn_prompt()
	_evolutions.speed_scale = speed_scale
	await _evolutions.play(found, party)


## Coroutine : la carte du bilan ; rend la main une fois fermée.
func _show_summary() -> void:
	var rows := BattleViews.exp_summary(_summary, _texts)
	var entries := _summary.get_entries()
	# Vignette peinte du Pokédex, comme la carte de capture : jamais le sprite provisoire.
	for i: int in rows.size():
		var species := entries[i].species_id
		if _data != null and _data.has_species(species):
			rows[i].portrait = PokedexArt.thumbnail(_data.get_species(species).dex)
	var card := _ensure_summary_card()
	await card.show_summary(rows, _texts.get_template(&"summary_continue"))
	_log_summary()
	exp_summary_shown.emit(_summary)
	await card.wait_closed()


## Journal de QA (builds debug) : une ligne par Pokémon du bilan.
func _log_summary() -> void:
	if not OS.is_debug_build():
		return
	for entry: ExpSummaryEntry in _summary.get_entries():
		var before := entry.points[0]
		var after := entry.points[-1]
		print("[qa] bilan : %s (équipe %d) +%d XP, N%d %d/%d → N%d %d/%d" % [
			entry.pokemon_name, entry.party_index, entry.exp_gained, entry.start_level,
			before.x, before.z, entry.end_level(), after.y, after.z])


## Le bilan (créé au premier besoin, centré dans l'écran de la HUD).
func _ensure_summary_card() -> ExpSummaryCard:
	if is_instance_valid(_summary_card):
		return _summary_card
	_summary_card = SUMMARY_CARD_SCENE.instantiate() as ExpSummaryCard
	_hud.get_screen().add_child(_summary_card)
	BattleHudLayout.place(_summary_card, BattleHudLayout.Slot.SUMMARY)
	_summary_card.speed_scale = _hud.speed_scale
	_summary_card.haptics_enabled = _hud.haptics_enabled
	_summary_card.haptic_played.connect(_hud.haptic_played.emit)
	return _summary_card


# --- Capture (jalon 5D) ---------------------------------------------------------------

## Coroutine : le lancer. Les cartes et le bandeau sortent, le dresseur lance la Ball sur le
## Pokémon sauvage, qui est absorbé ; la Ball tombe dans l'herbe.
func _play_throw(event: BattleEvent) -> void:
	if is_instance_valid(_hud):
		_hud.hide_card(BattleHud.Side.FOE)
		_hud.hide_card(BattleHud.Side.PLAYER)
		await _hud.hide_zone()
	if is_instance_valid(_stage):
		await _stage.play_throw(event.item_id)


## Coroutine : la capture réussit. Éclat doré avec le motif de vibration, puis le Pokémon est
## rangé et la carte de capture attend un toucher.
func _play_catch(event: BattleEvent) -> void:
	_haptic_busy = true
	_run_capture_haptics()
	if is_instance_valid(_stage):
		await _stage.play_catch_burst()
	while _haptic_busy:
		await get_tree().process_frame
	await _finish_capture(event)


## Coroutine : motif de vibration de la capture (lancée sans attendre, en parallèle de l'éclat).
func _run_capture_haptics() -> void:
	await HapticPattern.capture(get_tree(), _on_haptic, speed_scale)
	_haptic_busy = false


## Coroutine : range le Pokémon capturé et montre la carte de capture ([param event] : CAUGHT).
## Le même Pokémon (PV, PP, niveau) rejoint l'équipe, ou le stockage si elle est pleine.
func _finish_capture(event: BattleEvent) -> void:
	var pokemon := _wild_foe
	if pokemon == null:
		push_error("BattleDirector : capture sans Pokémon sauvage")
		return
	var party := _state.party as Party
	var joined := party != null and party.add(pokemon)
	if not joined:
		(_state.storage as PokemonStorage).add(pokemon)
	var species := pokemon.species_id
	var is_new: bool = _state.record_caught(species, _map_id)
	_state.stamp_meeting(pokemon, Pokemon.Origin.CAPTURE, _map_id)
	var first_capture: StringName = _state.MOMENT_FIRST_CAPTURE
	if not _state.has_moment(first_capture):
		_state.record_moment(first_capture, _map_id,
			{"species": String(species), "stored": not joined})
	pokemon_caught.emit(pokemon, not joined)
	if not is_instance_valid(_hud):
		return
	await _hud.hide_zone()
	# Rien du Pokédex n'est visible tant que Chen ne l'a pas activé (jalon 7, règle de
	# déblocage) : les données sont enregistrées, la ligne n'est pas montrée.
	var show_entry: bool = is_new and _state.flags.has_flag(StoryFlags.POKEDEX_ACTIVATED)
	# Vignette = artwork officiel (CB.2), jamais le sprite provisoire ; sans artwork, pas de vignette.
	var portrait: Texture2D = PokedexArt.portrait(_data.get_species(species).dex)
	var view := CaptureCardView.new(_texts.line_for(&"caught_title", event, _data), portrait,
		show_entry, _texts.line_for(&"pokedex_new", event, _data),
		_texts.line_for(&"joined_party" if joined \
			else CaptureGate.stored_key(_state.flags as StoryFlags), event, _data))
	await _ensure_capture_card().show_capture(view)


## Vibration d'une secousse de la Ball : signal toujours, vibration réelle si permise.
func _vibrate() -> void:
	HapticPattern.ball_shake(_on_haptic)


func _on_haptic(duration_ms: int) -> void:
	haptic_requested.emit(duration_ms)
	if haptics_enabled and (not is_instance_valid(_hud) or _hud.haptics_enabled):
		Haptics.vibrate(duration_ms)


## Le Sac de combat (créé au premier besoin, dans l'écran de la HUD, à son emplacement).
func _ensure_bag_panel() -> BattleBagPanel:
	if is_instance_valid(_bag_panel):
		return _bag_panel
	_bag_panel = BAG_PANEL_SCENE.instantiate() as BattleBagPanel
	_hud.get_screen().add_child(_bag_panel)
	BattleHudLayout.place(_bag_panel, BattleHudLayout.Slot.BAG)
	_bag_panel.speed_scale = _hud.speed_scale
	_bag_panel.haptics_enabled = _hud.haptics_enabled
	return _bag_panel


## Le choix du Pokémon (créé au premier besoin, dans l'écran de la HUD, à son emplacement).
func _ensure_party_picker() -> PartyPicker:
	if is_instance_valid(_party_picker):
		return _party_picker
	_party_picker = PARTY_PICKER_SCENE.instantiate() as PartyPicker
	_hud.get_screen().add_child(_party_picker)
	BattleHudLayout.place(_party_picker, BattleHudLayout.Slot.PARTY_PICKER)
	_party_picker.speed_scale = _hud.speed_scale
	_party_picker.haptics_enabled = _hud.haptics_enabled
	return _party_picker


## Le panneau ÉQUIPE (créé au premier besoin, dans l'écran de la HUD, à son emplacement).
func _ensure_party_panel() -> BattlePartyPanel:
	if is_instance_valid(_party_panel):
		return _party_panel
	_party_panel = PARTY_PANEL_SCENE.instantiate() as BattlePartyPanel
	_hud.get_screen().add_child(_party_panel)
	BattleHudLayout.place(_party_panel, BattleHudLayout.Slot.PARTY)
	_party_panel.speed_scale = _hud.speed_scale
	_party_panel.haptics_enabled = _hud.haptics_enabled
	return _party_panel


## La carte de capture (créée au premier besoin, centrée dans l'écran de la HUD).
func _ensure_capture_card() -> CaptureCard:
	if is_instance_valid(_capture_card):
		return _capture_card
	_capture_card = CAPTURE_CARD_SCENE.instantiate() as CaptureCard
	_hud.get_screen().add_child(_capture_card)
	BattleHudLayout.place(_capture_card, BattleHudLayout.Slot.CAPTURE)
	_capture_card.speed_scale = _hud.speed_scale
	_capture_card.haptics_enabled = _hud.haptics_enabled
	return _capture_card


## Coroutine : Vampigraine, les deux barres de PV en même temps : le Pokémon drainé perd
## ([member BattleEvent.hp]), celui d'en face gagne ([member BattleEvent.healed_hp]).
func _play_drain(event: BattleEvent) -> void:
	var victim: BattleHud.Side = _HUD_SIDE[event.side]
	var other: BattleHud.Side = BattleHud.Side.FOE if victim == BattleHud.Side.PLAYER \
		else BattleHud.Side.PLAYER
	var other_bar := _hud.get_card(other).get_hp_bar()
	# Lancée sans attendre : la barre qui gagne et la barre qui perd bougent ensemble.
	_hud.animate_hp(other, event.healed_hp, other_bar.get_max_hp(), false)
	await _hud.animate_hp(victim, event.hp, event.max_hp, false)
	while other_bar.is_animating():
		await get_tree().process_frame


## Coroutine : dégât de poison de fin de tour, le voile violet sur le Pokémon et la descente de la
## barre de PV en même temps ; rend la main quand les deux sont finis (au moins le voile). Le
## bandeau est vidé d'abord : sa phrase vient après (« X souffre du poison ! »), et celle d'avant
## (le poison de l'autre Pokémon, la dernière attaque) ne reste pas sous le voile (clôture du J9).
func _play_poison(event: BattleEvent) -> void:
	var side: BattleHud.Side = _HUD_SIDE[event.side]
	if is_instance_valid(_hud):
		_hud.clear_message()
	var veil: Array[bool] = [false]
	_run_veil(event.side, veil, event.status)
	if is_instance_valid(_hud):
		_hud.play_poison(side)
		await _hud.animate_hp(side, event.hp, event.max_hp, false)
	while not veil[0]:
		await get_tree().process_frame


## Coroutine lancée sans attente par [method _play_poison] : le voile, puis [param done] vrai.
func _run_veil(side: BattleEvent.SideId, done: Array[bool],
		status: StringName = StatusRules.POISON) -> void:
	if is_instance_valid(_stage):
		await _stage.play_poison(side, status)
	done[0] = true


## L'étiquette « PSN » se pose (STATUS_INFLICTED) ou part (STATUS_CURED) sur la carte du Pokémon
## de [param event] ; l'Antidote peut soigner un Pokémon de l'équipe qui n'est pas en jeu : alors
## aucune carte ne change.
func _play_status_tag(event: BattleEvent) -> void:
	var status := StatusRules.NONE
	if event.kind == BattleEvent.Kind.STATUS_INFLICTED or event.kind == BattleEvent.Kind.RESTED:
		status = event.status
	elif event.side != BattleEvent.SideId.FOE and not _is_in_play(event):
		return
	if is_instance_valid(_hud):
		_hud.set_status(_HUD_SIDE[event.side], status)
	if is_instance_valid(_stage):
		_stage.set_status(event.side, status)


## Espèce du Pokémon envoyé par [param side] d'après le SENT_OUT de [param events] (&"" si le
## moteur n'en a pas émis).
func _sent_out_species(events: Array[BattleEvent], side: BattleEvent.SideId) -> StringName:
	for event: BattleEvent in events:
		if event.kind == BattleEvent.Kind.SENT_OUT and event.side == side:
			return event.species_id
	return &""


## Pokémon du joueur décrit par [param event], retrouvé par sa place dans l'équipe
## ([member BattleEvent.party_index], remplie par le moteur) : jamais par espèce et nom, qui se
## confondent avec deux Pokémon identiques. Null si la place n'existe pas.
func _find_player_pokemon(event: BattleEvent) -> Pokemon:
	var party := _state.party as Party
	return party.get_at(event.party_index) if party != null else null


## La consigne de la fiche d'une capacité (Boot y branche le fichier de l'appareil).
func get_move_sheet_hint() -> MoveSheetHint:
	return _move_sheet_hint


## Consigne de la fiche d'une capacité, écrite sous les cartes aux premiers choix
## ([MoveSheetHint]) ; "" quand elle n'est plus due. La demander la compte comme affichée.
func _take_move_sheet_hint() -> String:
	if _texts == null or not _move_sheet_hint.is_due():
		return ""
	_move_sheet_hint.record_shown()
	return _texts.get_template(&"move_sheet_hint")


## Une fiche de capacité vient d'être ouverte : la consigne ne reviendra plus.
func _on_move_details_opened(_index: int) -> void:
	_move_sheet_hint.record_opened()


## Carte d'information du Pokémon de [param event]. Un Pokémon sauvage d'une espèce déjà
## capturée porte la Poké Ball du Pokédex (jamais un Pokémon de Dresseur ni le SPECTRE).
func _card_view(event: BattleEvent) -> BattleCardView:
	var view := BattleViews.card(event)
	if event.side == BattleEvent.SideId.FOE and _wild_foe != null and not event.disguised \
			and _state != null:
		view.caught = BattleViews.already_caught(event.species_id,
			_state.get(&"pokedex") as Pokedex, _state.get(&"flags") as StoryFlags)
	return view


## Pastilles d'équipe : [param event] vient d'être joué ; elles changent s'il le raconte.
func _track_pips(event: BattleEvent) -> void:
	if _pips.apply(event):
		_sync_pips()


## Pose l'état des pastilles des deux camps sur la HUD.
func _sync_pips() -> void:
	if not is_instance_valid(_hud):
		return
	_hud.set_party_states(BattleHud.Side.PLAYER, _pips.states(BattleEvent.SideId.PLAYER))
	_hud.set_party_states(BattleHud.Side.FOE, _pips.states(BattleEvent.SideId.FOE))


## Le Pokémon de [param event] est celui qui a sa carte (le Pokémon du joueur en jeu).
func _is_in_play(event: BattleEvent) -> bool:
	if _battle == null or _battle.get_player_side().active == null:
		return false
	var pokemon := _find_player_pokemon(event)
	return pokemon != null and pokemon == _battle.get_player_side().active.pokemon


## Coroutine : un Pokémon du joueur veut apprendre [member BattleEvent.move_id] mais connaît
## déjà quatre capacités : le [MoveLearnPrompt] (bandeau du combat, panneau dans l'écran de la
## HUD) fait choisir, puis dit la phrase. Rend la main une fois le panneau refermé.
func _offer_forget(event: BattleEvent) -> void:
	var pokemon := _find_player_pokemon(event)
	if pokemon == null or not is_instance_valid(_hud):
		push_error("BattleDirector : offre d'oubli impossible (« %s » pour « %s »)"
			% [event.move_id, event.pokemon_name])
		return
	_sync_learn_prompt()
	await get_move_learn_prompt().offer_forget(pokemon, event, _hud.get_message_banner(),
		_hud.get_screen())


## Réglages du combat relayés au déroulé « apprendre / oublier » (vitesse et vibrations de la
## HUD, confirmation de l'oubli, composant de test).
func _sync_learn_prompt() -> void:
	var learn := get_move_learn_prompt()
	learn.confirm_forget = confirm_forget
	learn.choice_cards_script = choice_cards_script
	if is_instance_valid(_hud):
		learn.speed_scale = _hud.speed_scale
		learn.haptics_enabled = _hud.haptics_enabled


## Libère les panneaux ouverts pendant le combat (oubli, Sac, carte de capture, ÉQUIPE, bilan).
func _free_panels() -> void:
	if _learn != null:
		_learn.release()
	for panel: Control in [_bag_panel, _capture_card, _party_picker, _party_panel,
			_summary_card]:
		if is_instance_valid(panel):
			panel.queue_free()
	_summary_card = null
	_bag_panel = null
	_capture_card = null
	_party_picker = null
	_party_panel = null


func _npc(map: GameMap, id: StringName) -> Node2D:
	if id.is_empty() or not is_instance_valid(map):
		return null
	return map.get_npc(id)


## La HUD multiplie ses durées par le facteur ; la scène et [method _wait] le donnent comme
## vitesse à leurs tweens : le mode auto raccourcit donc l'une et accélère les autres.
func _relay_speed() -> void:
	if is_instance_valid(_stage):
		_stage.speed_scale = _tween_speed()
		_stage.fx_speed = 1.0 / AUTO_SPEED if _auto else 1.0
	if is_instance_valid(_hud):
		_hud.speed_scale = speed_scale * AUTO_SPEED if _auto else speed_scale


## Vitesse des tweens de la scène et des attentes : [member speed_scale], accélérée tant que
## le mode auto joue.
func _tween_speed() -> float:
	return speed_scale / AUTO_SPEED if _auto else speed_scale


## Vrai tant que le mode auto joue le combat en cours.
func is_auto() -> bool:
	return _auto


func _on_auto_toggled(on: bool) -> void:
	_set_auto(on and _auto_allowed and _battle != null)


## Active ou coupe le mode auto : vitesse, tenue des messages et interrupteur de la HUD.
func _set_auto(on: bool) -> void:
	if is_instance_valid(_hud) and _hud.is_auto_on() != on:
		_hud.set_auto(on)
	if _auto == on:
		return
	_auto = on
	if is_instance_valid(_hud):
		# Tenue des messages raccourcie ; pas de vibration à chaque coup tant qu'il joue seul.
		if on:
			_auto_hold_base = _hud.message_hold_scale
			_auto_haptics_base = _hud.haptics_enabled
			_hud.message_hold_scale = _auto_hold_base * AUTO_SPEED
			_hud.haptics_enabled = false
		else:
			_hud.message_hold_scale = _auto_hold_base
			_hud.haptics_enabled = _auto_haptics_base
	_relay_speed()


## Action du mode auto : l'attaque la mieux notée ([method BattleAI.score_move]) parmi celles
## que le moteur permet, la première à égalité (aucun tirage) ; aucune attaque utile : le choix
## de l'IA « smart » (statut), puis la première capacité permise, Lutte sans PP. Jamais un
## changement, un objet ni la fuite.
func _auto_action() -> BattleAction:
	var own := _battle.get_player_side()
	var foe := _battle.get_foe_side()
	var best := -1
	var best_score := 0.0
	if own.active != null and foe.active != null and _data != null:
		for index: int in _battle.get_usable_moves():
			var move := _data.get_move(own.active.moves[index].move_id)
			# Jamais Destruction ni Explosion : le Pokémon du mode auto ne se met pas K.O. seul.
			if move == null or BattleAI.is_status_move(move) \
					or move.effect_of(MoveEffect.Kind.SELF_KO) != null \
					or not _battle.is_legal(BattleAction.move(index)):
				continue
			var score := BattleAI.score_move(move, own.active, foe.active,
				_data.get_type_chart(), 0, _battle.get_field())
			if score > best_score:
				best = index
				best_score = score
	if best >= 0:
		return BattleAction.move(best)
	if _auto_ai == null:
		_auto_ai = BattleAI.new(BattleAI.SMART)
		_auto_ai.status_draw = false
	var action := _auto_ai.choose(own, foe, _state.rng as GameRng, _data, _battle.get_field())
	if _battle.is_legal(action):
		return action
	for index: int in _battle.get_usable_moves():
		if _battle.is_legal(BattleAction.move(index)):
			return BattleAction.move(index)
	return BattleAction.move(BattleAction.STRUGGLE)


# --- Entrée des combats de Dresseur (dossier 05 §3, décision de Kevin du 2026-11-02) -----------

## Le joueur surfe (mise en scène « Surf » du combat, [SurfStaging]).
func _is_surfing() -> bool:
	var mount: Variant = _state.get(&"player_mount") if _state != null else null
	return mount != null and int(mount) == Mount.Kind.SURF


## Plan de l'entrée du combat de Dresseur de [param request] ([TrainerIntro]) : grand combat ou
## non, rangée de Poké Balls, images selon l'apparence du rival et « Réduire les animations ».
func trainer_intro(request: BattleRequest) -> TrainerIntro:
	var rival_look: Variant = _state.get(&"rival_look") if _state != null else null
	var reduce := is_instance_valid(_stage) and _stage.reduce_motion
	return TrainerIntro.build(request.trainer, request.foe_party, TrainerIntroCatalog.shared(),
		StringName(rival_look) if rival_look != null else TrainerIntro.RIVAL_ID, reduce)


## Coroutine : la séquence « VS » de [param intro] sur la HUD (rien sans HUD). Jamais sautée.
func _play_vs(intro: TrainerIntro) -> void:
	if not is_instance_valid(_hud):
		return
	var foe_name := _texts.trainer_display_name(intro.foe_name) if _texts != null \
		else intro.foe_name
	var player_name := _texts.player_name() if _texts != null else ""
	var banner := VsBanner.new()
	banner.speed_scale = speed_scale
	banner.step_started.connect(trainer_intro_step.emit)
	# Les dresseurs prennent leur place du « VS » (entiers sous les banderoles), puis reviennent.
	if is_instance_valid(_stage):
		_stage.move_trainers_to(&"vs", intro.duration(TrainerIntro.Step.VS_IN))
		banner.step_started.connect(func(step: TrainerIntro.Step) -> void:
			if step == TrainerIntro.Step.VS_OUT and is_instance_valid(_stage):
				_stage.move_trainers_to(&"entry", intro.duration(TrainerIntro.Step.VS_OUT)))
	_hud.add_child(banner)
	vs_started.emit(foe_name.to_upper(), intro.foe_title)
	var look: Variant = _state.get(&"player_look") if _state != null else null
	await banner.play(intro, foe_name, intro.foe_title, vs_foe_portrait(intro), player_name,
		vs_player_portrait(), StringName(look) if look != null else &"hero")
	banner.queue_free()


## Portrait de banderole de l'adversaire : l'image de la convention, sinon le portrait en pied du
## rival (rival / rivale), sinon son sprite de face (ou ses replis).
func vs_foe_portrait(intro: TrainerIntro) -> Texture2D:
	var path := intro.portrait_path(TrainerIntroStage.resource_exists)
	if not path.is_empty():
		return load(path) as Texture2D
	if intro.portrait_id == TrainerIntro.RIVAL_ID or intro.portrait_id == TrainerLooks.RIVALE:
		return load(TrainerLooks.rival_portrait_path(intro.portrait_id)) as Texture2D
	return TrainerIntroStage.foe_texture(intro)


## Portrait de banderole du joueur : son buste peint de banderole s'il existe (sans costume),
## sinon le buste du menu (apparence et costume portés).
func vs_player_portrait() -> Texture2D:
	var look: Variant = _state.get(&"player_look") if _state != null else null
	var costume := StringName(_state.call(&"worn_costume")) if _state != null \
		and _state.has_method(&"worn_costume") else &""
	var look_id := StringName(look) if look != null else &"hero"
	# Buste peint de banderole (`assets/ui/battle/vs/<apparence>.webp`), sauf costume porté.
	var catalog := TrainerIntroCatalog.shared()
	var painted := catalog.portrait_dir + String(look_id) + catalog.extension
	if costume.is_empty() and ResourceLoader.exists(painted):
		return load(painted) as Texture2D
	var path := TrainerLooks.bust_path(look_id, costume)
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Coroutine : attend [param seconds] (tween, temps simulable en test ; rien à speed_scale = 0).
func _wait(seconds: float) -> void:
	if speed_scale <= 0.0 or seconds <= 0.0:
		return
	var tween := create_tween()
	tween.set_speed_scale(_tween_speed())
	tween.tween_interval(seconds)
	await tween.finished


## Relaie les étapes des dresseurs de la scène ([signal trainer_intro_step]).
func _watch_intro() -> void:
	var view := _stage.get_trainer_intro_stage()
	if view != null and not view.step_started.is_connected(trainer_intro_step.emit):
		view.step_started.connect(trainer_intro_step.emit)


# --- J23 : rencontre Safari (`jalon-23.md` §2.3, dossier 26 §5) --------------------------------

## Rencontre Safari en cours (null hors rencontre Safari), pour les tests.
func get_safari_battle() -> SafariBattle:
	return _safari


## Coroutine : la rencontre Safari de [param request] ([method BattleRequest.safari]) contre
## [param foe] sur [param map]. Même scène que le combat sauvage (intro dans le décor, carte de
## l'adversaire, bandeau), mais aucun Pokémon du joueur : le dresseur de dos entre à la place du
## partenaire ([method BattleStage.play_trainer_enter]), ni carte ni pastilles du joueur. Grille
## de quatre boutons (SAFARI BALL ×n, APPÂT, CAILLOU, FUIR) ; le moteur [SafariBattle] décide
## tout. Ni XP, ni argent, ni bilan, ni évolution ; capture : le chemin habituel (équipe ou
## Stockage, Pokédex, carte de capture, [signal pokemon_caught]). La fin de visite (dernière
## Ball) est relevée par l'appelant au retour sur la carte ([member SafariVisit.active]).
func _run_safari(request: BattleRequest, map: GameMap, foe: Pokemon) -> int:
	_running = true
	_summary = ExpSummary.new()
	_wild_foe = foe
	# Ni équipe du joueur ni équipe adverse : aucune pastille (pas celles du combat d'avant).
	_pips.reset(null, null)
	_sync_pips()
	_map_id = map.map_id if is_instance_valid(map) else &""
	_trainer_id = &""
	_safari = SafariBattle.new(foe, _data, request.safari_visit, request.safari_ball_bonus,
		_state.rng as GameRng, request.safari_flee_factor)
	if is_instance_valid(_player):
		_player.set_input_enabled(false, REASON)
	battle_started.emit(_trainer_id)
	_relay_speed()
	var opening := _safari.start()
	var camera := _player.get_camera() if is_instance_valid(_player) else null
	if is_instance_valid(_stage) and camera != null and is_instance_valid(map):
		_stage.set_frame(map.get_battle_arena_rect(), Rect2(map.get_pixel_rect()))
		_stage.set_place(map.map_id, request.origin_cell)
		await _stage.play_wild_intro(camera, foe.species_id,
			Grid.cell_to_world(request.origin_cell))
		await _stage.play_trainer_enter()
	await _play_events(opening, null)
	while _safari.get_state() == SafariBattle.State.CHOOSING:
		var action := await _choose_safari_action()
		if not _safari.is_legal(action):
			continue
		await _play_events(_safari.submit(action), null)
	var outcome := _safari.get_outcome()
	if is_instance_valid(_hud):
		await _hud.hide_all()
		_hud.set_action_labels({})
	if is_instance_valid(_stage) and _stage.is_active():
		await _stage.exit()
	_free_panels()
	_running = false
	_safari = null
	_wild_foe = null
	if is_instance_valid(_player):
		_player.set_input_enabled(true, REASON)
	battle_finished.emit(_trainer_id, outcome)
	return outcome


## Coroutine : la grille Safari (libellés lus dans les textes de combat), le dresseur de dos
## revenu ; renvoie l'action choisie. ATTAQUER → Safari Ball, SAC → appât, ÉQUIPE → caillou,
## FUITE → FUIR (mêmes places que la grille habituelle).
func _choose_safari_action() -> BattleAction:
	if is_instance_valid(_stage):
		await _stage.play_trainer_enter()
	if _texts != null:
		_hud.set_action_labels(safari_action_labels(_texts, _safari.balls_left()))
	_hud.show_actions({
		ActionGrid.ATTACK: _safari.balls_left() > 0, ActionGrid.BAG: true,
		ActionGrid.TEAM: true, ActionGrid.RUN: true,
	})
	var chosen: StringName = await _hud.action_selected
	match chosen:
		ActionGrid.ATTACK:
			return BattleAction.safari_ball()
		ActionGrid.BAG:
			return BattleAction.bait()
		ActionGrid.TEAM:
			return BattleAction.rock()
	return BattleAction.run()


## Libellés des quatre boutons de la rencontre Safari, avec [param balls] Balls restantes.
static func safari_action_labels(texts: BattleText, balls: int) -> Dictionary[StringName, String]:
	return {
		ActionGrid.ATTACK: texts.safari_ball_label(balls),
		ActionGrid.BAG: texts.get_template(&"safari_action_bait"),
		ActionGrid.TEAM: texts.get_template(&"safari_action_rock"),
		ActionGrid.RUN: texts.get_template(&"safari_action_run"),
	}


## Variante de couleur (JOH6) du Pokémon n° [param index] de l'équipe de [param side] ; &"" si
## inconnu.
func _variant_of(side: BattleEvent.SideId, index: int) -> StringName:
	var party: Party = _side_parties.get(side)
	if party == null or index < 0 or index >= party.size():
		return &""
	var pokemon := party.get_at(index)
	return pokemon.variant if pokemon != null else &""
