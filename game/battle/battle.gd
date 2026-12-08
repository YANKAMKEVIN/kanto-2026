class_name Battle
extends RefCounted
## Moteur de combat au tour par tour, 1 contre 1 (jalon 4 §2.2 et §3.4). Classe pure.
##
## Le moteur ne joue rien : [method start] et [method submit] renvoient un journal de
## [BattleEvent] que la présentation joue ensuite. Aucune dépendance à l'arbre de scènes
## ni aux autoloads ; l'aléatoire vient uniquement du [GameRng] reçu (même graine, mêmes
## actions → même journal).
##
## Un tour ([method submit]) : choix de l'IA adverse, ordre (priorité de la capacité, puis
## Vitesse effective, puis tirage roll(2) à égalité : 1 = le joueur d'abord), exécution. Un
## Pokémon K.O. n'agit plus ; le combat s'arrête dès qu'un camp n'a plus de Pokémon valide
## (si les deux tombent ensemble, le joueur perd : J15 T24, Rouge/Bleu). En fin de tour,
## l'adversaire dont le Pokémon est K.O. envoie le suivant ; le joueur choisit le sien
## (jalon 7, [constant State.REPLACING]). Sans PP, seule Lutte est permise
## ([constant BattleAction.STRUGGLE]) : sans type, recul d'¼ des PV max du lanceur.
## Ordre des tirages : IA adverse (pick_index ; « smart » : tirage de statut à 1 sur 3 s'il a
## un statut neuf et utile, puis pick_index seulement à égalité, [BattleAI]),
## égalité de Vitesse, puis pour chaque
## action ceux de [DamageCalc] (ou la seule précision pour une capacité de statut) et un
## roll(100) par effet de [member MoveEffect.chance] < 100 (pas de tirage si sa cible est déjà
## K.O.). La fin de tour (Vampigraine, poison) et l'XP ne tirent rien.
##
## Fin de tour (jalon 5 Q28) : si le combat continue, chaque Pokémon porteur d'une graine de
## Vampigraine (le joueur d'abord, puis l'adversaire) perd la fraction de ses PV max fixée par
## la capacité (au moins 1) au profit du Pokémon d'en face, sauf si celui-ci est K.O. ; puis
## les remplaçants (voir plus haut).
##
## Poison (jalon 9 §2.1, [StatusRules]) : effet [code]status[/code] d'une capacité
## ([method _apply_effect]) ; en fin de tour, pour chaque camp (le joueur d'abord), la graine
## puis le poison : STATUS_DAMAGED (1/8 des PV max, au moins 1) ; un K.O. par le poison suit le
## chemin du K.O. (FAINTED, XP, fin du combat ou remplacement). Tout K.O. efface le statut
## ([method _faint]). Capture : [method StatusRules.catch_bonus] de la cible. Antidote :
## ITEM_USED puis STATUS_CURED ([method ItemUse.cure]).
##
## Statuts du J11 (`jalon-11.md` §2.2, dossier 14 §3.1, [StatusRules]) : avant de lancer sa
## capacité, chaque Pokémon passe [method StatusRules.check_act] — réveil ou dégel
## (STATUS_ENDED, il agit), ou empêchement (STATUS_PREVENTED : paralysie totale, sommeil, gel ;
## aucun PP dépensé). Tirages : roll(100) pour un Pokémon paralysé ou gelé, avant ceux de sa
## capacité ; roll(3) pour la durée du sommeil quand il est infligé. Vitesse ÷ 2 d'un Pokémon
## paralysé pour l'ordre ; brûlure : 1/16 en fin de tour (avec le poison, même place) et
## dégâts physiques ÷ 2 ([DamageCalc]). Une capacité Feu qui touche un Pokémon gelé le dégèle.
## Capacité de statut sans effet sur le type de la cible (Cage-Éclair sur Sol) : NO_EFFECT ;
## sur une cible qui a déjà un autre statut : FAILED (« Mais ça échoue ! »).
##
## XP (jalon 5 §2.3, Q23, Q24) : seulement si [member BattleRules.gives_exp] (règles nulles :
## pas d'XP, comme le combat du rival du 4B). Les [b]participants[/b] sont les Pokémon du
## joueur envoyés contre l'adversaire en jeu (liste remise à zéro quand l'adversaire change).
## Quand un Pokémon adverse tombe, juste après son FAINTED (donc avant BATTLE_ENDED ou l'envoi
## du suivant), l'XP de [ExpCalc] est partagée entre les participants encore debout : pour
## chacun, EXP_GAINED (une tranche par niveau traversé), LEVEL_UP, puis MOVE_LEARNED (le
## moteur apprend la capacité, un emplacement est libre) ou MOVE_FORGET_OFFERED (4 capacités :
## rien ne change, la présentation fera choisir). Aucune évolution (Q27).
## Les autres conséquences (soin, argent) sont décidées hors du moteur (TrainerData).
##
## Capture (jalon 5D §2.4, Q33) : [code]BattleAction.ball(id)[/code] n'est légale que si
## [member BattleRules.allow_balls] (sauvage) et que [param id] est une Ball de
## [member BattleRules.items]. Elle est jouée avant les capacités : BALL_THROWN, 0 à 3
## BALL_SHAKE, puis CAUGHT et BATTLE_ENDED (CAUGHT) — l'adversaire ne joue pas, pas d'XP (Q26,
## comme Rouge/Bleu) — ou BROKE_FREE, puis l'adversaire joue son tour. Ordre des tirages :
## ceux de [CaptureCalc] (0 à 4 roll(65536)), puis, en cas d'échec, l'IA adverse et son
## action. Le moteur ne touche pas au Sac : le directeur retire la Ball, range le Pokémon
## capturé (équipe ou [PokemonStorage]) et marque le Pokédex.
##
## Soin (jalon 6 §3.4, Q-10, Q-11) : [code]BattleAction.heal(id, index)[/code] n'est légale que
## si [member BattleRules.allow_heal_items], que [param id] est un objet de
## [member BattleRules.items] et que [method ItemUse.check_target] l'accepte sur le Pokémon
## [param index] de l'équipe (n'importe lequel, pas un K.O., pas à PV pleins). Jouée avant les
## capacités : ITEM_USED (PV rendus, bornés), puis l'adversaire joue son tour. Aucun tirage
## propre. Le moteur ne touche pas au Sac (le directeur retire l'objet une fois).
##
## Objets du jalon 20 (`jalon-20.md` §2.9.3, §2.9.4) : [code]BattleAction.use_item(id)[/code]
## (objet X, Muscle +, Poupée Poké) est légale si les objets sont permis
## ([member BattleRules.allow_heal_items]) et que l'objet sert dans ce combat (la Poupée : sauvage
## seulement) ; [method _use_battle_item]. Le Rappel est un soin donné à un Pokémon K.O. de
## l'équipe (jamais l'actif, qui n'est pas K.O. au moment de choisir) : ITEM_USED puis REVIVED.
##
## Changement de Pokémon (jalon 7, jalon-07.md §15.23) : [code]BattleAction.switch_to(index)
## [/code] est légale (sauvage comme dresseur) si [method check_switch] l'accepte : ni le
## Pokémon actif, ni un K.O. Jouée avant les capacités (priorité du changement, comme
## Rouge/Bleu) : WITHDRAWN (le sortant), SENT_OUT (le nouveau, ses niveaux de statistiques à
## zéro ; le sortant perd les siens et sa graine), puis l'adversaire joue son tour contre le
## nouveau. Aucun tirage propre. Le nouveau devient participant (XP) ; le sortant le reste.
## K.O. du Pokémon du joueur : en fin de tour, s'il lui reste un Pokémon valide, le moteur
## passe en [constant State.REPLACING] (l'adversaire, lui, envoie [method Party.first_able]) ;
## le joueur choisit par [method replace] (SENT_OUT, puis de nouveau CHOOSING ; ni retour, ni
## fuite). L'ordre de l'équipe ne change jamais.
##
## Changement de l'adversaire (jalon 13, dossier 16 §14, [AiSwitchRule]) : quand son IA rend
## [code]BattleAction.switch_to(index)[/code] (Dresseur « switch », au plus une fois), il passe
## avant les capacités : WITHDRAWN (camp adverse, nom du Dresseur), SENT_OUT du nouveau ; le
## Dresseur ne lance rien ce tour (tour consommé), le joueur agit contre le nouveau, puis la fin
## de tour. Le rappelé garde PV et statut (objet [Pokemon]) et perd ce que porte son [Battler]
## (niveaux, confusion, graine, Puissance, Patience) ; les participants (XP) repartent du
## Pokémon du joueur en jeu. Aucun tirage propre ; jamais pendant une action imposée.
## Jalon 12 (`jalon-12.md` §2.10, dossier 15 C-1 à C-3 ; fonctions en fin de fichier) : drain
## (DRAINED_HP après les dégâts), piège (TRAPPED ; fin de tour après la graine et le statut :
## TRAP_DAMAGED, TRAP_ENDED ; fuite et changement refusés par [method is_legal],
## [method is_player_trapped]), Entrave (MOVE_DISABLED ; capacité exclue de
## [method get_usable_moves], [method get_disabled_move] ; décompte en fin de tour, DISABLE_ENDED),
## Repos (RESTED, [method StatusRules.apply_rest]), Destruction / Explosion (SELF_KO ; si les deux
## derniers Pokémon tombent ensemble, le joueur perd, J15 T24), Sonicboom (dégâts fixes
## « value »). Tirages ajoutés : range_int des tours du piège, après ceux des dégâts. Fin de tour,
## pour chaque camp (le joueur d'abord) : graine, statut, piège, Entrave.
##
## « Charge puis frappe » (jalon 14, `jalon-14.md` §2.3, [ChargeRules]) : au tour 1, MOVE_USED
## (PP −1) puis CHARGE_STARTED, aucun dégât ; au tour 2, action imposée (comme Patience, ni
## changement, ni Sac, ni fuite ; l'IA adverse n'est pas consultée) : CHARGE_RELEASED, MOVE_USED
## sans PP, puis la frappe ordinaire — ou CHARGE_BROKEN si le Pokémon ne peut pas agir ou était
## endormi ou gelé. Invulnérable (Tunnel) : toute capacité qui le vise donne DODGED (PP dépensé),
## la riposte de Patience aussi ; une Ball donne BALL_BLOCKED (l'adversaire joue son tour).
## Téléport (jalon 14 §2.5) : contre un Dresseur, NOTHING_HAPPENED ; en combat sauvage,
## TELEPORTED puis BATTLE_ENDED ([constant Outcome.FLED] pour le joueur,
## [constant Outcome.FOE_FLED] pour le sauvage : ni XP, ni capture).
##
## Jackpot (jalon 15, `jalon-15.md` §2.7.3) : effet COINS, après les dégâts d'un coup réussi du
## joueur (même si la cible tombe) : COINS_SCATTERED, pièces ajoutées à la bourse du combat
## ([PayDayPurse], [method get_pay_day_coins]) ; celui de l'adversaire ne fait rien. Le moteur
## ne verse rien : [BattleConclusion] décide selon l'issue. Aucun tirage propre.
##
## Jalon 19 (Dévorêve, Hurlement, Bélier, Ultralaser ; fonctions en fin de fichier). Règles de
## Rouge/Bleu (`pret/pokered`), sauf deux **décisions de Kevin du 2026-10-16** (« comme la 2e
## génération ») :
## - Dévorêve (REQUIRES_SLEEP + DRAIN) : sur une cible qui ne dort pas, MOVE_MISSED (comme
##   `MoveHitTest` de RB : « rate son attaque »), PP dépensé, aucun tirage de dégâts ; sinon les
##   dégâts, puis DRAINED_HP (moitié des dégâts, au moins 1) ;
## - Hurlement (FORCE_SWITCH, ne rate jamais, priorité −6) : en combat sauvage, SCARED_AWAY sur la
##   cible puis BATTLE_ENDED (FOE_FLED si le joueur l'a lancé, FLED si le sauvage chasse le
##   Pokémon du joueur : pas de défaite) ; le test de niveau de RB (`SwitchAndTeleportEffect`)
##   n'est pas repris, comme pour Téléport. Contre un Dresseur, **décision de Kevin** (RB : échec) :
##   changement forcé, FORCED_OUT puis SENT_OUT d'un Pokémon apte de réserve tiré au hasard
##   (pick_index, aucun tirage s'il n'y en a qu'un), dans les deux sens et sans choix du joueur ;
##   FAILED si la cible n'a aucun autre Pokémon apte ;
## - Bélier (RECOIL_DAMAGE) : RECOIL, ¼ des dégâts infligés (au moins 1, `RecoilEffect_` de RB),
##   même si la cible tombe ; la fraction vient des données (Damoclès ⅓, Sacrifice ¼) ;
## - Cyclone (FORCE_SWITCH, décision de Kevin du 2026-10-16) : comme Hurlement, mais peut rater ;
## - Ultralaser (RECHARGE) : après un coup qui touche, le lanceur se repose au tour suivant
##   (action imposée comme une charge : ni choix du joueur, ni IA, ni changement) : RECHARGING,
##   sans MOVE_USED ni PP ni tirage, avant tout contrôle de statut [D]. **Décision de Kevin** (RB :
##   pas de repos après un K.O.) : repos même si le coup met la cible K.O., face au remplaçant.
##   Pas de repos après un raté ou sans effet. Perdu au changement, au K.O., à la fin du combat.
##
## Jalon 27 (Pied Sauté, Pied Voltige, Riposte ; règles de Rouge/Bleu, `pret/pokered`,
## `PrintMoveFailureText` et `HandleCounterMove`) :
## - CRASH : la capacité rate (MOVE_MISSED), est esquivée (DODGED, Tunnel) ou n'a aucun effet
##   (NO_EFFECT, Spectre) → CRASHED sur le lanceur, [member MoveEffect.amount] PV (1 en RB), puis
##   son K.O. éventuel. Aucun tirage propre ;
## - COUNTER (Riposte, priorité −1) : si le dernier coup reçu d'une capacité adverse était de type
##   Normal ou Combat ([member Battler.counter_damage] > 0), précision ordinaire (un roll(100)),
##   puis DAMAGE « counter » de 2 × ces dégâts, sans type, statistiques, critique ni mur (touche
##   un Spectre, comme RB) ; sinon MOVE_MISSED sans tirage. Le type compte, pas la catégorie : une
##   capacité Normal spéciale (Météores) se riposte, une capacité Eau ou Psy jamais. Riposte
##   contre Riposte rate.
##
## Mode SPECTRE (jalon 19, `jalon-19.md` §2.3, dossier 22 §6.2 ; [member BattleRules.ghost]) :
## chaque branche est gardée par les règles, hors mode spectre rien ne change (ni tirage ni
## ordre). Tout événement du camp adverse est masqué ([GhostDisguise]). L'adversaire ne fait
## que parler (action SPEAK imposée : ni IA ni tirage → GHOST_SPOKE). Le joueur agit d'abord ;
## une capacité choisie donne GHOST_SCARED (ni PP, ni tirage, ni décompte de la confusion),
## sauf sommeil ou gel ([method GhostRule.fear_applies]) qui gardent leur contrôle
## ([method StatusRules.check_act] : STATUS_PREVENTED, ou STATUS_ENDED puis la peur). La fuite
## réussit toujours ([member BattleRules.flee_always], sans tirage) ; une Ball n'est jamais
## légale ([method refuses_balls]) ; soins et changement le sont. La fin de tour ne change
## pas (poison, brûlure du joueur).

## REPLACING (jalon 7) : le Pokémon du joueur est K.O., il doit en choisir un autre
## ([method replace]) ; ajouté en fin d'enum.
enum State { READY, CHOOSING, OVER, REPLACING }
## Réponse de [method check_switch] : OK, ou la raison du refus.
## EGG (JOH0) : un œuf ne combat pas ; ajouté en fin d'enum.
enum SwitchCheck { OK, NO_POKEMON, FAINTED, ACTIVE, EGG }
## FOE_FLED (jalon 14) : le Pokémon sauvage s'est enfui (Téléport) ; ajouté en fin d'enum.
enum Outcome { NONE, WIN, LOSS, FLED, CAUGHT, FOE_FLED }

## Taux de capture à partir duquel un Pokémon sauvage retient Hurlement ([method _restrain_force_out]).
const LEGEND_CATCH_RATE: int = 3
## Un légendaire sauvage maintient Hurlement une fois sur tant.
const FORCE_OUT_ODDS: int = 4
const STRUGGLE_ID: StringName = &"struggle"
## Patience (CT34, jalon 11) : capacité dont la riposte est un DAMAGE de ce nom.
const BIDE_ID: StringName = &"bide"
## Mimique (jalon 30) : ne se copie pas elle-même.
const MIRROR_MOVE_ID: StringName = &"mirror_move"
## Pas de capacité imposée ([method get_locked_move]).
const NO_LOCK: int = -1
## Confusion (jalon 11, dossier 14 §3.2, défauts) : 1 à 4 tours, 33 % de se frapper.
const CONFUSION_MIN_TURNS: int = 1
const CONFUSION_MAX_TURNS: int = 4
const CONFUSION_HIT_CHANCE: int = 33

var _player: BattleSide
var _foe: BattleSide
var _data: PokemonData
var _rng: GameRng
var _rules: BattleRules
var _state: State = State.READY
var _outcome: Outcome = Outcome.NONE
var _turn: int = 0
## Tentatives de fuite déjà ratées de ce combat (C de la formule, [FleeCalc]).
var _flee_attempts: int = 0
## Pokémon du joueur envoyés contre l'adversaire en jeu (XP, §2.3).
var _participants: Array[Pokemon] = []
## Pokémon qui ont déjà tenté d'agir ce tour-ci (apeurement, jalon 11).
var _acted: Array[Battler] = []
## Dégâts portés par la dernière capacité offensive ([method _strike]) : drain (jalon 12).
var _strike_damage: int = 0
## Pièces du Jackpot éparpillées par le joueur pendant ce combat (jalon 15).
var _purse: PayDayPurse = PayDayPurse.new()
## Terrain du combat : la météo (attaques de Johto, lot 1).
var _field: BattleField = BattleField.new()
## Johto, lot 3a : la capacité en cours touche sans tirage de précision (Verrouillage).
var _sure_hit: bool = false
## Johto, lot 3a : la capacité en cours frappe un Pokémon qui s'en va (Poursuite).
var _pursuing: bool = false
## Johto, lot 3b : place de l'équipe choisie pour Relais par l'action en cours (−1 : la première
## apte pour le joueur, au hasard pour l'adversaire).
var _baton_target: int = -1


## [param rules] : les règles du combat ([BattleRules]) ; null = comportement du 4B (combat
## du rival : pas de fuite, pas de Sac). L'aléatoire vient de [param rng].
func _init(player_side: BattleSide, foe_side: BattleSide, data: PokemonData,
		rng: GameRng, rules: BattleRules = null) -> void:
	_player = player_side
	_foe = foe_side
	_data = data
	_rng = rng
	_rules = rules
	if _foe.ai == null:
		_foe.ai = BattleAI.new()


## Règles du combat (null = comportement du 4B).
func get_rules() -> BattleRules:
	return _rules


func get_state() -> State:
	return _state


## Issue du point de vue du joueur (NONE tant que le combat continue).
func get_outcome() -> Outcome:
	return _outcome


## Numéro du dernier tour joué (0 avant le premier).
func get_turn() -> int:
	return _turn


func get_player_side() -> BattleSide:
	return _player


func get_foe_side() -> BattleSide:
	return _foe


## Terrain du combat (météo ; attaques de Johto). Lecture seule hors du moteur.
func get_field() -> BattleField:
	return _field


## Pièces du Jackpot éparpillées par le joueur depuis le début du combat (versées ou non selon
## l'issue : [method BattleConclusion.resolve]).
func get_pay_day_coins() -> int:
	return _purse.total()


## Participants actuels : Pokémon du joueur envoyés contre l'adversaire en jeu (copie).
func get_participants() -> Array[Pokemon]:
	return _participants.duplicate()


## Présente les camps et envoie les deux Pokémon. Tableau vide (push_error) si le combat a
## déjà commencé ou si un camp n'a aucun Pokémon valide.
func start() -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if _state != State.READY or not _player.has_able() or not _foe.has_able():
		push_error("Battle : start impossible (déjà commencé ou camp sans Pokémon)")
		return events
	var started := BattleEvent.new(BattleEvent.Kind.BATTLE_STARTED, BattleEvent.SideId.FOE)
	started.trainer_name = _foe.trainer_name
	_disguise(started)
	events.append(started)
	_send_out(_foe, events)
	_send_out(_player, events)
	_state = State.CHOOSING
	return events


## Emplacements des capacités du joueur qui ont des PP (vide = seule Lutte est permise).
func get_usable_moves() -> Array[int]:
	if _player.active == null:
		return []
	return _player.active.usable_moves()


## Emplacement de la capacité imposée au Pokémon du joueur (Patience, tours 2 et 3 ; tour 2
## d'une charge, jalon 14 : le joueur ne choisit rien, la présentation soumet
## [code]BattleAction.move(index)[/code] sans attendre), ou [constant NO_LOCK].
func get_locked_move() -> int:
	if _player.active == null or not _player.active.is_action_locked():
		return NO_LOCK
	return _player.active.locked_slot()


## Vrai si [param action] est permise au joueur maintenant. Pendant une Patience, seule l'action
## imposée l'est ([method get_locked_move]).
func is_legal(action: BattleAction) -> bool:
	if _state != State.CHOOSING or action == null:
		return false
	var locked := get_locked_move()
	if locked != NO_LOCK:
		return action.kind == BattleAction.Kind.MOVE and action.move_index == locked
	if _refused_by_trap(action):
		return false
	if action.kind == BattleAction.Kind.RUN:
		return _rules != null and _rules.can_flee
	if action.is_heal():
		return _is_legal_heal(action)
	if action.kind == BattleAction.Kind.SWITCH:
		return check_switch(action.target) == SwitchCheck.OK
	if action.kind == BattleAction.Kind.KEY_ITEM:
		return _is_flute(action.item_id) and flute_has_effect()
	if action.kind == BattleAction.Kind.ITEM:
		var battle_item := _battle_item(action)
		if battle_item != null:
			return can_use_heal_items() and battle_item.usable_in(item_context())
		if not can_use_balls() or refuses_balls():
			return false
		var item := _rules.items.get_item(action.item_id)
		return item != null and item.category == ItemData.Category.BALL
	if action.kind != BattleAction.Kind.MOVE:
		return false
	var usable := get_usable_moves()
	if action.move_index == BattleAction.STRUGGLE:
		return usable.is_empty()
	return usable.has(action.move_index)


## Le Pokémon [param party_index] de l'équipe du joueur peut-il entrer en jeu ? OK, ou la
## raison : pas de Pokémon à cette place, K.O., ou déjà en jeu. Ne regarde pas l'état du
## combat ([method is_legal] et [method replace] le font).
func check_switch(party_index: int) -> SwitchCheck:
	var pokemon := _player.party.get_at(party_index)
	if pokemon == null:
		return SwitchCheck.NO_POKEMON
	if pokemon.is_fainted():
		return SwitchCheck.FAINTED
	if pokemon.is_egg():
		return SwitchCheck.EGG
	if _player.active != null and _player.active.pokemon == pokemon:
		return SwitchCheck.ACTIVE
	return SwitchCheck.OK


## Vrai si le Pokémon du joueur est K.O. et qu'il doit en choisir un autre ([method replace]).
func needs_replacement() -> bool:
	return _state == State.REPLACING


## Envoie le Pokémon [param party_index] à la place du Pokémon du joueur K.O. (hors tour :
## aucun tirage, l'adversaire ne joue pas) : SENT_OUT, puis le combat attend de nouveau un
## choix. Tableau vide (push_error) si aucun remplacement n'est attendu ou si
## [method check_switch] refuse ce Pokémon.
func replace(party_index: int) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if _state != State.REPLACING or check_switch(party_index) != SwitchCheck.OK:
		push_error("Battle : remplacement refusé (état %s, place %d)"
			% [State.find_key(_state), party_index])
		return events
	_send_out(_player, events, _player.party.get_at(party_index))
	_state = State.CHOOSING
	return events


## Vrai si le joueur peut tenter de fuir maintenant (règles du combat sauvage).
func can_flee() -> bool:
	return _state == State.CHOOSING and _rules != null and _rules.can_flee


## Vrai si le joueur peut lancer une Ball maintenant (combat sauvage, objets connus). Le Sac
## n'est pas consulté : avoir une Ball est l'affaire du directeur.
func can_use_balls() -> bool:
	return _state == State.CHOOSING and _rules != null and _rules.allow_balls \
		and _rules.items != null


## Vrai si les Balls sont refusées dans ce combat (combat SPECTRE, jalon 19 ; sauvage
## « uncatchable », jalon 21) : le Sac s'ouvre ([method can_use_balls]), mais aucune Ball n'est
## légale ; le directeur l'annonce sans rien retirer du Sac ni jouer de tour.
func refuses_balls() -> bool:
	return _rules != null and (_rules.ghost or _rules.uncatchable)


## Vrai si le joueur peut donner un soin maintenant (règles, objets connus). Ni le Sac ni la
## cible ne sont consultés ici ([method is_legal] vérifie la cible).
func can_use_heal_items() -> bool:
	return _state == State.CHOOSING and _rules != null and _rules.allow_heal_items \
		and _rules.items != null


## Vrai si le joueur peut jouer d'un objet clé maintenant (passe systèmes 2 : la Poké Flûte ;
## objets connus). Ni le Sac ni l'effet ne sont consultés ([method flute_has_effect]).
func can_use_key_items() -> bool:
	return _state == State.CHOOSING and _rules != null and _rules.items != null


## Vrai si la Flûte réveillerait quelqu'un : un Pokémon endormi non K.O. dans l'une des deux
## équipes ([method PokeFluteRules.sleepers]). Sans effet, elle ne prend pas le tour (le
## directeur le dit sans rien soumettre).
func flute_has_effect() -> bool:
	return not PokeFluteRules.sleepers(_player.party, _foe.party).is_empty()


## Contexte d'usage des objets de ce combat ([constant ItemData.CONTEXT_WILD_BATTLE] ou
## [constant ItemData.CONTEXT_TRAINER_BATTLE]).
func item_context() -> StringName:
	if _rules != null and _rules.wild:
		return ItemData.CONTEXT_WILD_BATTLE
	return ItemData.CONTEXT_TRAINER_BATTLE


## Joue un tour entier avec l'action du joueur. Tableau vide (push_error) si l'action est
## illégale ou si le combat n'attend pas de choix.
func submit(action: BattleAction) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if not is_legal(action):
		push_error("Battle : action refusée (état %s, capacité %d)" % [State.find_key(_state),
			action.move_index if action != null else -99])
		return events
	_turn += 1
	_acted.clear()
	var started := BattleEvent.new(BattleEvent.Kind.TURN_STARTED, BattleEvent.SideId.PLAYER)
	started.turn = _turn
	events.append(started)
	if action.kind == BattleAction.Kind.RUN:
		_attempt_flee(events)
		return events
	if action.is_heal():
		_use_heal(action, events)
		return events
	if action.kind == BattleAction.Kind.SWITCH:
		_switch(action.target, events)
		return events
	if action.kind == BattleAction.Kind.ITEM:
		var battle_item := _battle_item(action)
		if battle_item != null:
			_use_battle_item(battle_item, events)
		else:
			_throw_ball(action.item_id, events)
		return events
	if action.kind == BattleAction.Kind.KEY_ITEM:
		_play_flute(events)
		return events
	var foe_action := _foe_action()
	if foe_action.kind == BattleAction.Kind.SWITCH:
		# Poursuite (Johto, lot 3a) : elle frappe le Pokémon rappelé avant qu'il parte.
		if _is_pursuit(_player, action):
			_pursue(_player, action, events)
			if _state == State.OVER:
				return events
			if not _foe.active.pokemon.is_fainted():
				_foe_switch(foe_action.target, events)
		else:
			_foe_switch(foe_action.target, events)
			_execute(_player, action, events)
		if _state == State.OVER:
			return events
		_end_turn(events)
		return events
	var order: Array[BattleSide] = [_player, _foe]
	if _player_goes_second(action, foe_action):
		order = [_foe, _player]
	var actors: Array[Battler] = [order[0].active, order[1].active]
	for i: int in order.size():
		var side := order[i]
		if side.active != actors[i] or actors[i].pokemon.is_fainted():
			continue
		_execute(side, action if side == _player else foe_action, events)
		if _state == State.OVER:
			return events
	_end_turn(events)
	return events


## Tentative de fuite (jouée avant les capacités, §2.2). Réussite → FLED puis BATTLE_ENDED
## (FLED), le combat s'arrête. Échec → FLEE_FAILED puis l'adversaire joue son tour. Ordre des
## tirages : FleeCalc (roll(256), seulement si la fuite n'est pas assurée), puis, en cas
## d'échec, l'IA adverse et l'exécution de son action.
func _attempt_flee(events: Array[BattleEvent]) -> void:
	# Combat SPECTRE (jalon 19) : la fuite réussit toujours, sans tirage.
	if _rules != null and _rules.flee_always:
		events.append(_event(BattleEvent.Kind.FLED, _player))
		_finish(Outcome.FLED, events)
		return
	var player_speed: int = _player.active.pokemon.stats.get(&"spe", 0)
	var foe_speed: int = _foe.active.pokemon.stats.get(&"spe", 0)
	if FleeCalc.can_flee(player_speed, foe_speed, _flee_attempts, _rng):
		events.append(_event(BattleEvent.Kind.FLED, _player))
		_finish(Outcome.FLED, events)
		return
	_flee_attempts += 1
	events.append(_event(BattleEvent.Kind.FLEE_FAILED, _player))
	_foe_turn_alone(events)


## Lancer de la Ball [param item_id] sur le Pokémon sauvage (joué avant les capacités, §2.4).
## Capturé → BALL_THROWN, 3 BALL_SHAKE, CAUGHT puis BATTLE_ENDED (CAUGHT) : l'adversaire ne
## joue pas, aucune XP. Libéré → BALL_THROWN, 0 à 3 BALL_SHAKE, BROKE_FREE, puis l'adversaire
## joue son tour.
func _throw_ball(item_id: StringName, events: Array[BattleEvent]) -> void:
	var item := _rules.items.get_item(item_id)
	if _ball_blocked(item, events):
		return
	var target := _foe.active.pokemon
	var species := _data.get_species(target.species_id)
	var thrown := _event(BattleEvent.Kind.BALL_THROWN, _foe)
	thrown.item_id = item_id
	thrown.item_name = item.name
	events.append(thrown)
	var catch_rate := species.catch_rate if species != null else 1
	var bonus := item.catch_bonus * (_rules.capture_multiplier \
		if catch_rate > CaptureCalc.LEGENDARY_CATCH_RATE else 1.0)
	var result := CaptureCalc.throw_ball(target.max_hp(), target.hp,
		CaptureCalc.played_rate(catch_rate), bonus, _rng, StatusRules.catch_bonus(target.status))
	for i: int in result.shakes:
		var shake := _event(BattleEvent.Kind.BALL_SHAKE, _foe)
		shake.shake = i + 1
		events.append(shake)
	if result.caught:
		events.append(_event(BattleEvent.Kind.CAUGHT, _foe))
		_finish(Outcome.CAUGHT, events)
		return
	events.append(_event(BattleEvent.Kind.BROKE_FREE, _foe))
	_foe_turn_alone(events)


## Soin [member BattleAction.item_id] donné au Pokémon [member BattleAction.target] de
## l'équipe (joué avant les capacités, §3.4) : ITEM_USED (PV rendus, 0 pour un Antidote), puis
## STATUS_CURED si un statut a été soigné (jalon 9), puis l'adversaire joue son tour.
func _use_heal(action: BattleAction, events: Array[BattleEvent]) -> void:
	var item := _rules.items.get_item(action.item_id)
	var pokemon := _player.party.get_at(action.target)
	var fainted := pokemon.is_fainted()
	var amount := ItemUse.restore(item, pokemon)
	var cured := ItemUse.cure(item, pokemon)
	var used := _pokemon_event(BattleEvent.Kind.ITEM_USED, BattleEvent.SideId.PLAYER, pokemon)
	used.item_id = action.item_id
	used.item_name = item.name
	# Rappel (jalon 20) : la phrase est « … reprend connaissance ! » (REVIVED), pas « récupère ».
	used.amount = 0 if fainted else amount
	events.append(used)
	if fainted:
		var revived := _pokemon_event(BattleEvent.Kind.REVIVED, BattleEvent.SideId.PLAYER,
			pokemon)
		revived.amount = amount
		events.append(revived)
	if cured != StatusRules.NONE:
		var cured_event := _pokemon_event(BattleEvent.Kind.STATUS_CURED,
			BattleEvent.SideId.PLAYER, pokemon)
		cured_event.status = cured
		events.append(cured_event)
	_foe_turn_alone(events)


## Changement volontaire (joué avant les capacités) : WITHDRAWN, SENT_OUT du Pokémon
## [param party_index], puis l'adversaire joue son tour contre lui.
func _switch(party_index: int, events: Array[BattleEvent]) -> void:
	# Poursuite (Johto, lot 3a) : un adversaire qui la connaît choisit avant le changement ; s'il
	# la lance, elle frappe le sortant (puissance doublée) et prend son tour.
	var foe_action := _foe_action() if _knows_pursuit(_foe) else null
	if foe_action != null and _is_pursuit(_foe, foe_action):
		_pursue(_foe, foe_action, events)
		if _state == State.OVER:
			return
		if not _player.active.pokemon.is_fainted():
			events.append(_event(BattleEvent.Kind.WITHDRAWN, _player))
			_send_out(_player, events, _player.party.get_at(party_index))
		_end_turn(events)
		return
	events.append(_event(BattleEvent.Kind.WITHDRAWN, _player))
	_send_out(_player, events, _player.party.get_at(party_index))
	_foe_turn_alone(events, foe_action)


## Objet de combat de [param action] (jalon 20 : [method ItemData.has_battle_use]), ou null (une
## Ball, un soin, un objet inconnu).
func _battle_item(action: BattleAction) -> ItemData:
	if action.is_heal() or _rules == null or _rules.items == null:
		return null
	var item := _rules.items.get_item(action.item_id)
	return item if item != null and item.has_battle_use() else null


## Objet de combat [param item] sur le Pokémon actif du joueur (jalon 20, joué avant les
## capacités, aucun tirage propre) : Poupée Poké → ITEM_ESCAPE puis BATTLE_ENDED (FLED), sans
## tour adverse ; objet X → BATTLE_ITEM_USED, STAT_CHANGED (ou STAT_UNCHANGED au plafond) ;
## Muscle + → BATTLE_ITEM_USED, FOCUSED (ou FAILED, déjà concentré) ; Défense Spéc. (Johto, lot
## 3b) → BATTLE_ITEM_USED, SCREEN_STARTED « mist » (ou FAILED) ; puis l'adversaire joue.
func _use_battle_item(item: ItemData, events: Array[BattleEvent]) -> void:
	if item.battle_use == ItemData.BATTLE_USE_ESCAPE:
		var escape := _event(BattleEvent.Kind.ITEM_ESCAPE, _player)
		escape.item_id = item.id
		escape.item_name = item.name
		events.append(escape)
		_finish(Outcome.FLED, events)
		return
	var used := _event(BattleEvent.Kind.BATTLE_ITEM_USED, _player)
	used.item_id = item.id
	used.item_name = item.name
	events.append(used)
	var active := _player.active
	if item.battle_use == ItemData.BATTLE_USE_STAT_STAGE:
		var applied := active.change_stage(item.battle_stat, item.battle_stages)
		var changed := _event(BattleEvent.Kind.STAT_CHANGED if applied != 0
			else BattleEvent.Kind.STAT_UNCHANGED, _player)
		changed.stat = item.battle_stat
		changed.stages = applied if applied != 0 else item.battle_stages
		changed.stage = active.get_stage(item.battle_stat)
		events.append(changed)
	elif item.battle_use == ItemData.BATTLE_USE_MIST:
		# Défense Spéc. (Johto, lot 3b) : la Brume sur l'équipe du joueur ; déjà là : FAILED.
		if _player.screen_turns(JohtoStateRules.MIST) > 0:
			_append_failed(_player, &"", events)
		else:
			_player.screens[JohtoStateRules.MIST] = MoveEffect.SCREEN_TURNS
			var started := _event(BattleEvent.Kind.SCREEN_STARTED, _player)
			started.move_id = JohtoStateRules.MIST
			events.append(started)
	elif item.battle_use == ItemData.BATTLE_USE_CRIT_UP:
		if active.focused:
			_append_failed(_player, &"", events)
		else:
			active.focused = true
			events.append(_event(BattleEvent.Kind.FOCUSED, _player))
	_foe_turn_alone(events)


## Poké Flûte (passe systèmes 2, dossier 24 §8 ; jouée avant les capacités, aucun tirage
## propre) : FLUTE_PLAYED, un FLUTE_WOKE par Pokémon réveillé (joueur, puis adversaire),
## ALL_WOKE, puis l'adversaire joue. Le tour est pris.
func _play_flute(events: Array[BattleEvent]) -> void:
	events.append(_event(BattleEvent.Kind.FLUTE_PLAYED, _player))
	var sleepers := PokeFluteRules.sleepers(_player.party, _foe.party)
	for pokemon: Pokemon in PokeFluteRules.wake_all(sleepers):
		var mine := _player.party.index_of(pokemon) >= 0
		var side := _player if mine else _foe
		var woke := _pokemon_event(BattleEvent.Kind.FLUTE_WOKE,
			BattleEvent.SideId.PLAYER if mine else BattleEvent.SideId.FOE, pokemon)
		woke.on_field = side.active != null and side.active.pokemon == pokemon
		events.append(woke)
	events.append(_event(BattleEvent.Kind.ALL_WOKE, _player))
	_foe_turn_alone(events)


## Vrai si [param item_id] est la Poké Flûte des objets du combat.
func _is_flute(item_id: StringName) -> bool:
	if _rules == null or _rules.items == null:
		return false
	var item := _rules.items.get_item(item_id)
	return item != null and item.key_use == ItemData.KEY_USE_POKE_FLUTE


func _is_legal_heal(action: BattleAction) -> bool:
	if not can_use_heal_items():
		return false
	var item := _rules.items.get_item(action.item_id)
	var pokemon := _player.party.get_at(action.target)
	return item != null and pokemon != null \
		and ItemUse.check_target(item, pokemon, item_context()) == ItemUse.Check.OK


## Tour où seul l'adversaire agit (fuite ratée, Pokémon libéré, soin) : son IA choisit (sauf
## [param chosen], action déjà choisie), il joue, puis la fin de tour.
func _foe_turn_alone(events: Array[BattleEvent], chosen: BattleAction = null) -> void:
	var foe_action := chosen if chosen != null else _foe_action()
	if _foe.active.pokemon.is_fainted():
		return
	if foe_action.kind == BattleAction.Kind.SWITCH:
		_foe_switch(foe_action.target, events)
		_end_turn(events)
		return
	_execute(_foe, foe_action, events)
	if _state == State.OVER:
		return
	_end_turn(events)


## Action de l'adversaire : imposée pendant sa Patience ou sa charge (aucun tirage), sinon celle
## de son IA. Un changement que le moteur refuse (combat sauvage, place invalide) est remplacé
## par une capacité (l'IA ne change plus).
func _foe_action() -> BattleAction:
	# Combat SPECTRE (jalon 19) : il ne fait que parler, ni IA ni tirage.
	if _rules != null and _rules.ghost:
		return BattleAction.speak()
	if _foe.active != null and _foe.active.is_action_locked():
		return BattleAction.move(_foe.active.locked_slot())
	var action := _foe.ai.choose(_foe, _player, _rng, _data, _field)
	if action.kind == BattleAction.Kind.SWITCH and not _foe_can_switch_to(action.target):
		push_error("Battle : changement adverse refusé (place %d)" % action.target)
		return _foe.ai.choose(_foe, _player, _rng, _data, _field)
	return _restrain_force_out(action)


## Légendaire sauvage (taux de capture ≤ [constant LEGEND_CATCH_RATE]) : Hurlement met fin au combat,
## or il en faut beaucoup, des tours, pour le capturer. Décision de Kevin du 2026-11-06 : il garde
## l'attaque mais ne s'en sert pas tout le temps ; une fois sur [constant FORCE_OUT_ODDS] seulement
## il la maintient, sinon il joue une autre capacité. Soit 1 tour sur 16 avec quatre capacités.
func _restrain_force_out(action: BattleAction) -> BattleAction:
	if _rules == null or not _rules.wild or action.kind != BattleAction.Kind.MOVE \
			or action.move_index == BattleAction.STRUGGLE:
		return action
	var pokemon := _foe.active.pokemon
	var species := _data.get_species(pokemon.species_id)
	var move := _data.get_move(_foe.active.moves[action.move_index].move_id)
	if species == null or species.catch_rate > LEGEND_CATCH_RATE or move == null \
			or move.effect_of(MoveEffect.Kind.FORCE_SWITCH) == null:
		return action
	var others := _foe.active.usable_moves()
	others.erase(action.move_index)
	if others.is_empty() or _rng.pick_index(FORCE_OUT_ODDS) == 0:
		return action
	return BattleAction.move(others[0] if others.size() == 1 \
		else others[_rng.pick_index(others.size())])


## Le Dresseur adverse peut-il envoyer le Pokémon [param party_index] ? Jamais en combat
## sauvage ; ni le Pokémon en jeu, ni un K.O.
func _foe_can_switch_to(party_index: int) -> bool:
	var pokemon := _foe.party.get_at(party_index)
	return not _foe.trainer_name.is_empty() and (_rules == null or not _rules.wild) \
		and pokemon != null and not pokemon.is_fainted() and pokemon != _foe.active.pokemon


## Changement de l'adversaire (joué avant les capacités) : WITHDRAWN (« {trainer} rappelle … »),
## puis SENT_OUT du Pokémon [param party_index].
func _foe_switch(party_index: int, events: Array[BattleEvent]) -> void:
	var withdrawn := _event(BattleEvent.Kind.WITHDRAWN, _foe)
	withdrawn.trainer_name = _foe.trainer_name
	events.append(withdrawn)
	_send_out(_foe, events, _foe.party.get_at(party_index))


## Fin du combat sur [param outcome] : BATTLE_ENDED, plus aucun choix.
func _finish(outcome: Outcome, events: Array[BattleEvent]) -> void:
	_outcome = outcome
	_state = State.OVER
	var ended := BattleEvent.new(BattleEvent.Kind.BATTLE_ENDED, BattleEvent.SideId.PLAYER)
	ended.outcome = _outcome
	ended.trainer_name = _foe.trainer_name
	events.append(ended)


## Fin du tour (le combat continue) : pour chaque camp (le joueur d'abord), drain de
## Vampigraine puis dégâts du poison ; puis l'adversaire envoie son remplaçant ; un joueur dont
## le Pokémon est K.O. devra choisir le sien (REPLACING).
func _end_turn(events: Array[BattleEvent]) -> void:
	_player.active.flinched = false
	_foe.active.flinched = false
	_player.active.enduring = false
	_foe.active.enduring = false
	_weather_tick(events)
	if _state == State.OVER:
		return
	_future_hits(events)
	if _state == State.OVER:
		return
	for side: BattleSide in [_player, _foe]:
		_rampage_fatigue(side, events)
		_drain_seed(side, events)
		if _state == State.OVER:
			return
		_status_damage(side, events)
		if _state == State.OVER:
			return
		_trap_damage(side, events)
		if _state == State.OVER:
			return
		_curse_damage(side, events)
		if _state == State.OVER:
			return
		_disable_countdown(side, events)
		_encore_countdown(side, events)
		_screen_countdown(side, events)
	_perish_countdown(events)
	if _state == State.OVER:
		return
	if _foe.active.pokemon.is_fainted():
		_send_out(_foe, events)
	if _player.active.pokemon.is_fainted():
		_state = State.REPLACING


## Vampigraine en fin de tour : le Pokémon de [param side], s'il porte une graine et tient
## debout, perd sa fraction de PV max (au moins 1) au profit du Pokémon d'en face, sauf si
## celui-ci est K.O. (rien ne se passe alors).
func _drain_seed(side: BattleSide, events: Array[BattleEvent]) -> void:
	var seeded := side.active
	var other_side := _foe if side == _player else _player
	var other := other_side.active.pokemon
	if not seeded.is_seeded() or seeded.pokemon.is_fainted() or other.is_fainted():
		return
	var victim := seeded.pokemon
	var drained := _event(BattleEvent.Kind.DRAINED, side)
	drained.amount = victim.take_damage(maxi(floori(victim.max_hp() * seeded.seed_fraction), 1))
	drained.hp = victim.hp
	var before := other.hp
	other.hp = mini(other.hp + drained.amount, other.max_hp())
	drained.healed = other.hp - before
	drained.healed_hp = other.hp
	events.append(drained)
	if victim.is_fainted():
		_faint(side, events)
		_check_end(events)


## Statut à dégâts en fin de tour ([method StatusRules.end_turn_damage]) : le Pokémon de
## [param side], s'il tient debout et est empoisonné, perd ses PV (STATUS_DAMAGED) ; K.O. →
## [method _faint] et peut-être la fin du combat.
func _status_damage(side: BattleSide, events: Array[BattleEvent]) -> void:
	var victim := side.active.pokemon
	var amount := StatusRules.end_turn_damage(victim)
	# Jalon 23 (T18) : poison grave, N/16 croissant ([ToxicRules]) ; soigné → oublié.
	var toxic := _toxic_tick(side.active)
	if toxic > 0:
		amount = toxic
	if amount <= 0:
		return
	var damaged := _event(BattleEvent.Kind.STATUS_DAMAGED, side)
	damaged.status = StatusRules.TOXIC if toxic > 0 else victim.status
	damaged.amount = victim.take_damage(amount)
	damaged.hp = victim.hp
	events.append(damaged)
	if victim.is_fainted():
		_faint(side, events)
		_check_end(events)


## Jalon 23 (T18) : fin de tour du poison grave de [param battler] : compteur +1 puis dégâts
## ([method ToxicRules.end_turn_damage]) ; 0 s'il n'est pas (ou plus) gravement empoisonné.
func _toxic_tick(battler: Battler) -> int:
	if not battler.toxic:
		return 0
	if battler.pokemon.status != StatusRules.POISON:
		battler.toxic = false
		battler.toxic_counter = ToxicRules.reset_counter()
		return 0
	if battler.pokemon.is_fainted():
		return 0
	battler.toxic_counter = ToxicRules.next_counter(battler.toxic_counter)
	return ToxicRules.end_turn_damage(battler.pokemon, battler.toxic_counter)


func _player_goes_second(player_action: BattleAction, foe_action: BattleAction) -> bool:
	# Combat SPECTRE (jalon 19) : le joueur d'abord (SPEAK n'a pas de capacité), sans tirage.
	if foe_action.kind == BattleAction.Kind.SPEAK:
		return false
	var player_priority := _priority(_player, player_action)
	var foe_priority := _priority(_foe, foe_action)
	if player_priority != foe_priority:
		return foe_priority > player_priority
	var player_speed := _speed(_player)
	var foe_speed := _speed(_foe)
	if player_speed != foe_speed:
		return foe_speed > player_speed
	return _rng.roll(2) == 2


## Vitesse effective du Pokémon en jeu de [param side] pour l'ordre d'action : niveaux de
## statistiques compris, ÷ 2 s'il est paralysé (jalon 11, [StatusRules]).
func _speed(side: BattleSide) -> int:
	return floori(side.active.effective_stat(&"spe")
		* StatusRules.speed_multiplier(side.active.pokemon.status))


func _priority(side: BattleSide, action: BattleAction) -> int:
	var move := _data.get_move(_move_id(side, action))
	return move.priority if move != null else 0


func _move_id(side: BattleSide, action: BattleAction) -> StringName:
	if action.move_index == BattleAction.STRUGGLE:
		return STRUGGLE_ID
	return side.active.moves[action.move_index].move_id


func _execute(side: BattleSide, action: BattleAction, events: Array[BattleEvent]) -> void:
	if action.kind == BattleAction.Kind.SPEAK:
		_acted.append(side.active)
		events.append(_event(BattleEvent.Kind.GHOST_SPOKE, side))
		return
	if side == _player and _rules != null and _rules.ghost:
		_ghost_scare(side, events)
		return
	# Encore (Johto, lot 3b) : la capacité imposée remplace celle choisie plus tôt dans le tour.
	action = _encored(side, action)
	_baton_target = action.target
	var user := side.active
	var target_side := _foe if side == _player else _player
	var target := target_side.active
	var move_id := _move_id(side, action)
	var move := _data.get_move(move_id)
	if move == null:
		push_error("Battle : capacité inconnue « %s »" % move_id)
		return
	_acted.append(user)
	if _recharge_turn(side, events):
		return
	if _blocked_by_disable(side, action, events):
		user.clear_rampage()
		user.clear_rollout()
		return
	# Patience : s'endormir ou geler la rompt, même si le Pokémon se réveille ou dégèle ici.
	var status_before := user.pokemon.status
	var bide_frozen := user.is_biding() and (user.pokemon.status == StatusRules.SLEEP
		or user.pokemon.status == StatusRules.FREEZE)
	var can_act := _can_act(side, events, move.effect_of(MoveEffect.Kind.SLEEP_ONLY) != null)
	var charge_broken := user.is_charging() and ChargeRules.breaks_charge(status_before, can_act)
	if not can_act or bide_frozen or charge_broken:
		_break_bide(side, events)
		_break_charge(side, events)
		# Mania interrompue (jalon 30) : elle s'arrête, sans confusion [D]. Roulade aussi.
		user.clear_rampage()
		user.clear_rollout()
		return
	if user.is_biding():
		_continue_bide(side, target_side, events)
		return
	var released := _release_charge(side, events)
	# Mania (jalon 30) : les tours imposés ne dépensent pas de PP.
	var rampaging := user.is_rampaging()
	# Roulade (Johto, lot 3a) : seul le premier tour dépense un PP.
	var rolling := user.is_rolling()
	var used := _event(BattleEvent.Kind.MOVE_USED, side)
	used.move_id = move_id
	if action.move_index == BattleAction.STRUGGLE:
		used.pp = -1
	else:
		var slot := user.moves[action.move_index]
		if not released and not rampaging and not rolling:
			slot.use()
		used.pp = slot.pp
	events.append(used)
	user.last_move_slot = action.move_index
	# Riposte (jalon 27) : seule la capacité adverse la plus récente peut être ripostée.
	target.counter_damage = 0
	target.mirror_damage = 0
	# Jalon 24 (T13) : Métronome lance une capacité tirée au hasard, comme si le Pokémon la
	# connaissait (les PP de Métronome sont dépensés, pas ceux de la capacité tirée).
	if move.effect_of(MoveEffect.Kind.METRONOME) != null:
		move = MetronomeRules.pick(_data, _rng)
		if move == null:
			user.raging = false
			_append_failed(side, move_id, events)
			return
		move_id = move.id
		var called := _event(BattleEvent.Kind.MOVE_USED, side)
		called.move_id = move_id
		called.pp = -1
		events.append(called)
	user.last_move_id = move_id
	# Lien du Destin (Johto, lot 3b) : il ne tient que jusqu'à la capacité suivante du lanceur.
	user.destiny_bond = false
	# Mimique (jalon 30) : la capacité devient celle que la cible a lancée en dernier.
	if move.effect_of(MoveEffect.Kind.MIRROR) != null:
		move = _mirrored_move(side, target_side, move, used, events)
		if move == null:
			user.raging = false
			return
		move_id = move.id
	user.raging = move.effect_of(MoveEffect.Kind.RAGE) != null
	# Ténacité (Johto, lot 2) : la série de Ténacité s'arrête dès qu'il lance autre chose.
	if move.effect_of(MoveEffect.Kind.ENDURE) == null:
		user.endure_chain = 0
	# Ronflement (Johto, lot 3a) : seulement endormi ; éveillé, il échoue (PP dépensé).
	if move.effect_of(MoveEffect.Kind.SLEEP_ONLY) != null \
			and user.pokemon.status != StatusRules.SLEEP:
		_append_failed(side, move_id, events)
		return
	# Verrouillage (Johto, lot 3a) : la capacité qui suit touche la cible visée, une seule fois.
	_sure_hit = user.lock_on_target != null and user.lock_on_target == target
	user.lock_on_target = null
	_advance_rampage(side, action, move, rampaging)
	if not released and _start_charge(side, action, move, events):
		return
	if _dodged(target_side, move, events):
		user.clear_rollout()
		_crash(move, side, events)
		_self_ko(move, side, target_side, events)
		return
	if _misses_awake_target(move, side, target_side, events):
		return
	# Prescience (Johto, lot 3a) : rien maintenant, la vision frappe deux tours plus tard.
	if move.effect_of(MoveEffect.Kind.DELAYED_HIT) != null:
		_foresee(move, side, target_side, events)
		return
	# Clonage (Johto, lot 2) : relevé avant le coup (un clone brisé protège encore de ses effets).
	var shielded := target.has_substitute()
	if move.is_damaging():
		var struck := _strike(side, target_side, _powered(move, side), events)
		_roll_on(user, move, struck)
		if not struck:
			_crash(move, side, events)
			_self_ko(move, side, target_side, events)
			return
	elif move.effect_of(MoveEffect.Kind.COUNTER) != null \
			or move.effect_of(MoveEffect.Kind.MIRROR_COAT) != null:
		if not _counter(move, side, target_side, events):
			return
	elif move.effect_of(MoveEffect.Kind.OHKO) != null:
		if not _ohko_lands(side, target_side, move, events):
			return
	elif not _sure_hit and not DamageCalc.accuracy_check(user, target, move, _rng,
			_field.weather):
		_append_missed(side, move_id, events)
		_self_ko(move, side, target_side, events)
		return
	elif shielded and GuardRules.substitute_blocks_move(move):
		_append_failed(side, move_id, events)
		return
	for effect: MoveEffect in move.effects:
		if shielded and GuardRules.substitute_blocks(effect):
			continue
		_apply_effect(effect, move, side, target_side, events)
	if _self_ko(move, side, target_side, events):
		return
	_destiny_bond(side, target, events)
	if target.pokemon.is_fainted():
		_faint(target_side, events)
	if user.pokemon.is_fainted():
		_faint(side, events)
	_check_end(events)


## Le lanceur peut-il agir ? Dans l'ordre (`jalon-11.md` §2.2) : statut durable
## ([method StatusRules.check_act] : réveil ou dégel → STATUS_ENDED et il agit ; paralysie
## totale, sommeil, gel → STATUS_PREVENTED), apeurement (FLINCHED), confusion (CONFUSION_ENDED
## et il agit ; sinon CONFUSION_CHECK puis 33 % de se frapper : HURT_ITSELF). Faux : rien
## n'est lancé, aucun PP dépensé. Un Pokémon endormi ne sort pas de sa confusion.
## [param sleep_ok] (Ronflement, Johto lot 3a) : le sommeil ne l'empêche pas d'agir.
func _can_act(side: BattleSide, events: Array[BattleEvent], sleep_ok: bool = false) -> bool:
	var battler := side.active
	var pokemon := battler.pokemon
	var status := pokemon.status
	var act := StatusRules.check_act(pokemon, _rng)
	if act == StatusRules.Act.WOKE_UP or act == StatusRules.Act.THAWED:
		var ended := _event(BattleEvent.Kind.STATUS_ENDED, side)
		ended.status = status
		events.append(ended)
	elif StatusRules.prevents_action(act) and not (sleep_ok and act == StatusRules.Act.ASLEEP):
		var prevented := _event(BattleEvent.Kind.STATUS_PREVENTED, side)
		prevented.status = status
		events.append(prevented)
		return false
	if battler.flinched:
		events.append(_event(BattleEvent.Kind.FLINCHED, side))
		return false
	if battler.is_confused():
		battler.confusion_turns -= 1
		if battler.confusion_turns == 0:
			events.append(_event(BattleEvent.Kind.CONFUSION_ENDED, side))
			return true
		events.append(_event(BattleEvent.Kind.CONFUSION_CHECK, side))
		if _rng.roll(100) <= CONFUSION_HIT_CHANCE:
			var hurt := _event(BattleEvent.Kind.HURT_ITSELF, side)
			hurt.amount = pokemon.take_damage(DamageCalc.confusion_damage(battler, _rng))
			hurt.hp = pokemon.hp
			events.append(hurt)
			if pokemon.is_fainted():
				_faint(side, events)
				_check_end(events)
			return false
	return true


## Patience (CT34, dossier 14 §6.3) : tours 2 et 3 de l'action imposée, sans MOVE_USED ni PP.
## Tour 2 : BIDE_STORING. Tour 3 : BIDE_UNLEASHED, puis 2 × les dégâts directs reçus depuis la
## préparation, au plus les PV de la cible (sans type, statistiques ni précision : un DAMAGE
## « bide »), ou FAILED si rien n'a été reçu.
func _continue_bide(side: BattleSide, target_side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	if user.bide_stage == 1:
		user.bide_stage = 2
		events.append(_event(BattleEvent.Kind.BIDE_STORING, side))
		return
	events.append(_event(BattleEvent.Kind.BIDE_UNLEASHED, side))
	var stock := user.bide_stock
	user.clear_bide()
	var target := target_side.active
	if stock <= 0 or target.pokemon.is_fainted():
		_append_failed(side, BIDE_ID, events)
		return
	if target.invulnerable:
		events.append(_event(BattleEvent.Kind.DODGED, target_side))
		return
	var damage := _move_damage(target_side, mini(2 * stock, target.pokemon.hp), BIDE_ID, events)
	if damage.kind == BattleEvent.Kind.DAMAGE:
		_record_hit(target_side, damage.amount, null, events)
	if target.pokemon.is_fainted():
		_faint(target_side, events)
	_check_end(events)


## Rupture de la Patience du Pokémon de [param side] (s'il en avait une) : BIDE_BROKEN, sauf
## s'il est K.O. (le K.O. suffit) ; le stock est perdu.
func _break_bide(side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	if user == null or not user.is_biding():
		return
	user.clear_bide()
	if not user.pokemon.is_fainted():
		events.append(_event(BattleEvent.Kind.BIDE_BROKEN, side))


## Coup direct d'une capacité adverse reçu par le Pokémon de [param target_side] : compté dans
## sa Patience s'il en a une (poison, brûlure, graine, recul, confusion n'y passent pas), et
## retenu pour Riposte si [param move] se riposte ([method _counterable] ; sinon effacé ; null :
## la riposte de Patience, sans type en RB), et sa Frénésie (jalon 30).
func _record_hit(target_side: BattleSide, amount: int, move: MoveData,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target == null:
		return
	if target.is_biding():
		target.bide_stock += amount
	target.counter_damage = amount if _counterable(move) else 0
	# Voile Miroir (Johto, lot 3a) : tout coup spécial adverse se renvoie.
	target.mirror_damage = amount if move != null and move.category == MoveData.Category.SPECIAL \
		else 0
	_build_rage(target_side, amount, events)


## Riposte (jalon 27, `HandleCounterMove` de RB) : capacités dont les dégâts se ripostent, de
## type Normal ou Combat (Lutte comprise, Normal en RB) ; ni Riposte, ni Patience.
func _counterable(move: MoveData) -> bool:
	if move == null or move.effect_of(MoveEffect.Kind.COUNTER) != null:
		return false
	if move.id == STRUGGLE_ID:
		return true
	return not move.typeless and (move.type == &"normal" or move.type == &"fighting")


## Pied Sauté, Pied Voltige (jalon 27, effet CRASH) : après un raté, une esquive ou une immunité,
## le lanceur s'écrase (CRASHED, [member MoveEffect.amount] PV) ; K.O. → [method _faint].
func _crash(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	var effect := move.effect_of(MoveEffect.Kind.CRASH)
	var user := side.active.pokemon
	if effect == null or user.is_fainted():
		return
	var crashed := _event(BattleEvent.Kind.CRASHED, side)
	crashed.move_id = move.id
	crashed.amount = user.take_damage(effect.amount)
	crashed.hp = user.hp
	events.append(crashed)
	if user.is_fainted():
		_faint(side, events)
		_check_end(events)


## Riposte (jalon 27, COUNTER) : sans coup Normal ou Combat à renvoyer, MOVE_MISSED sans tirage ;
## sinon la précision ordinaire, puis 2 × [member Battler.counter_damage] à la cible (DAMAGE
## « counter », sans type ni mur). Faux si elle rate.
func _counter(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> bool:
	var user := side.active
	var target := target_side.active
	var mirror := move.effect_of(MoveEffect.Kind.MIRROR_COAT) != null
	var received := user.mirror_damage if mirror else user.counter_damage
	if received <= 0 or target.pokemon.is_fainted() or (not _sure_hit
			and not DamageCalc.accuracy_check(user, target, move, _rng, _field.weather)):
		_append_missed(side, move.id, events)
		return false
	# Voile Miroir (Johto, lot 3a) : typé Psy, sans effet sur un Pokémon Ténèbres.
	if mirror and _data.get_type_chart().multiplier(move.type, target.types) == 0.0:
		var immune := _event(BattleEvent.Kind.NO_EFFECT, target_side)
		immune.move_id = move.id
		events.append(immune)
		return false
	var damage := _move_damage(target_side, 2 * received, move.id, events)
	if damage.kind == BattleEvent.Kind.DAMAGE:
		_record_hit(target_side, damage.amount, move, events)
	return true


## Les coups d'une capacité offensive (une capacité HITS en porte plusieurs : précision au
## premier seulement ; nombre tiré après le premier coup, roll(8) pour 2 à 5 ; arrêt au K.O.).
## Faux si elle rate ou n'a aucun effet (rien d'autre ne se passe).
func _strike(side: BattleSide, target_side: BattleSide, move: MoveData,
		events: Array[BattleEvent]) -> bool:
	var user := side.active
	var target := target_side.active
	var hits_effect := move.hits_effect()
	var hits := 1
	var done := 0
	_strike_damage = 0
	# Baston (Johto, lot 3a) : un coup par équipier en forme, chacun de sa puissance.
	var powers: Array[int] = []
	if move.effect_of(MoveEffect.Kind.BEAT_UP) != null:
		powers = JohtoMoveRules.beat_up_powers(side.party, _data)
		if powers.is_empty():
			_append_failed(side, move.id, events)
			return false
		hits = powers.size()
	while done < hits:
		var hit_move := move if powers.is_empty() else move.with_power(powers[done])
		var result := DamageCalc.compute(user, target, hit_move, _data.get_type_chart(), _rng,
			done == 0 and not _sure_hit, _field.weather)
		if done == 0:
			if not result.hit:
				_append_missed(side, move.id, events)
				return false
			if result.effectiveness == 0.0:
				var immune := _event(BattleEvent.Kind.NO_EFFECT, target_side)
				immune.move_id = move.id
				events.append(immune)
				return false
			if hits_effect != null:
				hits = _hit_count(hits_effect)
		var amount := result.amount
		# Protection, Mur Lumière (passe systèmes 2) : dégâts ÷ 2, sauf coup critique.
		if not result.critical and target_side.is_screened_from(move):
			amount = maxi(amount / 2, 1)
		# Faux-Chage (Johto, lot 3a) : la cible garde au moins 1 PV (un clone encaisse tout).
		if move.effect_of(MoveEffect.Kind.FALSE_SWIPE) != null and not target.has_substitute():
			amount = JohtoMoveRules.false_swipe_cap(amount, target.pokemon.hp)
		var damage := _move_damage(target_side, amount, move.id, events)
		damage.effectiveness = result.effectiveness
		damage.critical = result.critical
		if damage.kind == BattleEvent.Kind.DAMAGE:
			_record_hit(target_side, damage.amount, move, events)
		_strike_damage += damage.amount
		done += 1
		_thaw_by_fire(move, target_side, events)
		if target.pokemon.is_fainted():
			break
	if hits_effect != null or not powers.is_empty():
		var multi := _event(BattleEvent.Kind.MULTI_HIT, target_side)
		multi.move_id = move.id
		multi.amount = done
		events.append(multi)
	return true


## Nombre de coups d'un effet HITS : fixe (2 et 2), ou 2 à 5 (roll(8) : 1–3 → 2, 4–6 → 3,
## 7 → 4, 8 → 5).
func _hit_count(effect: MoveEffect) -> int:
	if effect.min_hits == effect.max_hits:
		return effect.min_hits
	var draw := _rng.roll(8)
	if draw <= 3:
		return 2
	if draw <= 6:
		return 3
	return 4 if draw == 7 else 5


## K.O. en un coup (passe systèmes 2, [OhkoRules]) : la capacité touche-t-elle ? Sinon l'annonce :
## type sans effet (NO_EFFECT), niveau inférieur (FAILED), tirage raté (MOVE_MISSED).
func _ohko_lands(side: BattleSide, target_side: BattleSide, move: MoveData,
		events: Array[BattleEvent]) -> bool:
	var target := target_side.active
	if not move.typeless and _data.get_type_chart().multiplier(move.type,
			target.types_against(move.type)) == 0.0:
		var immune := _event(BattleEvent.Kind.NO_EFFECT, target_side)
		immune.move_id = move.id
		events.append(immune)
		return false
	var user_level := side.active.pokemon.level
	var target_level := target.pokemon.level
	if not OhkoRules.level_allows(user_level, target_level):
		_append_failed(side, move.id, events)
		return false
	if not _sure_hit and _rng.roll(100) > OhkoRules.accuracy(move.accuracy, user_level,
			target_level):
		_append_missed(side, move.id, events)
		return false
	return true


## Soin (passe systèmes 2) : le lanceur récupère [member MoveEffect.fraction] de ses PV max (au
## moins 1) ; à PV pleins, la capacité échoue.
func _heal(effect: MoveEffect, move: MoveData, side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var user := side.active.pokemon
	if user.hp >= user.max_hp():
		_append_failed(side, move.id, events)
		return
	var before := user.hp
	var fraction := WeatherRules.heal_fraction(effect, _field.weather)
	user.hp = mini(user.hp + maxi(floori(user.max_hp() * fraction), 1), user.max_hp())
	var healed := _event(BattleEvent.Kind.HEALED, side)
	healed.amount = user.hp - before
	events.append(healed)


## Protection, Mur Lumière (passe systèmes 2) : le mur protège le camp du lanceur
## [constant MoveEffect.SCREEN_TURNS] tours ; déjà levé → la capacité échoue.
func _raise_screen(effect: MoveEffect, move: MoveData, side: BattleSide,
		events: Array[BattleEvent]) -> void:
	if side.screen_turns(effect.screen) > 0:
		_append_failed(side, move.id, events)
		return
	side.screens[effect.screen] = MoveEffect.SCREEN_TURNS
	var started := _event(BattleEvent.Kind.SCREEN_STARTED, side)
	started.move_id = effect.screen
	events.append(started)


## Fin de tour : chaque mur du camp perd un tour ; à 0, SCREEN_ENDED.
func _screen_countdown(side: BattleSide, events: Array[BattleEvent]) -> void:
	for screen: StringName in side.screens.keys():
		side.screens[screen] -= 1
		if side.screens[screen] <= 0:
			side.screens.erase(screen)
			var ended := _event(BattleEvent.Kind.SCREEN_ENDED, side)
			ended.move_id = screen
			events.append(ended)


## K.O. en un coup qui a touché : dégâts = PV restants de la cible, puis OHKO.
func _ohko(move: MoveData, target_side: BattleSide, events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target.pokemon.is_fainted():
		return
	var damage := _move_damage(target_side, target.pokemon.hp, move.id, events)
	if damage.kind != BattleEvent.Kind.DAMAGE:
		return
	_record_hit(target_side, damage.amount, move, events)
	# Ténacité (Johto, lot 2) : la cible a tenu, ce n'est pas un K.O. en un coup.
	if target.pokemon.is_fainted():
		events.append(_event(BattleEvent.Kind.OHKO, target_side))


## Une capacité Feu qui touche un Pokémon gelé le dégèle (STATUS_ENDED ; jalon 11).
func _thaw_by_fire(move: MoveData, target_side: BattleSide, events: Array[BattleEvent]) -> void:
	var target := target_side.active.pokemon
	if move.typeless or move.type != &"fire" or target.is_fainted() \
			or target.status != StatusRules.FREEZE:
		return
	target.cure_status()
	var ended := _event(BattleEvent.Kind.STATUS_ENDED, target_side)
	ended.status = StatusRules.FREEZE
	events.append(ended)


func _apply_effect(effect: MoveEffect, move: MoveData, side: BattleSide,
		target_side: BattleSide, events: Array[BattleEvent]) -> void:
	var move_id := move.id
	match effect.kind:
		MoveEffect.Kind.SEED:
			var target := target_side.active
			if target.pokemon.is_fainted():
				return
			if target.has_any_type(effect.immune_types):
				var immune := _event(BattleEvent.Kind.NO_EFFECT, target_side)
				immune.move_id = move_id
				events.append(immune)
			elif target.is_seeded():
				# Déjà une graine : la capacité échoue (même message qu'un raté).
				_append_missed(side, move_id, events)
			else:
				target.seed_fraction = effect.fraction
				events.append(_event(BattleEvent.Kind.SEEDED, target_side))
		MoveEffect.Kind.STAT_STAGE:
			var affected_side := side if effect.target == MoveEffect.Target.SELF else target_side
			var affected := affected_side.active
			if affected.pokemon.is_fainted():
				return
			if effect.chance < 100 and _rng.roll(100) > effect.chance:
				return
			if _misted(effect, move, affected_side, events):
				return
			var applied := affected.change_stage(effect.stat, effect.stages)
			var kind := BattleEvent.Kind.STAT_CHANGED if applied != 0 \
				else BattleEvent.Kind.STAT_UNCHANGED
			var changed := _event(kind, affected_side)
			changed.stat = effect.stat
			changed.stages = applied if applied != 0 else effect.stages
			changed.stage = affected.get_stage(effect.stat)
			events.append(changed)
		MoveEffect.Kind.RECOIL:
			var user := side.active.pokemon
			var recoil := _event(BattleEvent.Kind.RECOIL, side)
			recoil.amount = user.take_damage(maxi(floori(user.max_hp() * effect.fraction), 1))
			recoil.hp = user.hp
			events.append(recoil)
		MoveEffect.Kind.STATUS:
			_inflict_status(effect, move, target_side, events)
		MoveEffect.Kind.CONFUSION:
			_confuse(effect, move, side, target_side, events)
		MoveEffect.Kind.FLINCH:
			var target := target_side.active
			if target.pokemon.is_fainted():
				return
			if effect.chance < 100 and _rng.roll(100) > effect.chance:
				return
			if not _acted.has(target):
				target.flinched = true
		MoveEffect.Kind.CRIT_UP:
			if side.active.focused:
				_append_failed(side, move_id, events)
			else:
				side.active.focused = true
				events.append(_event(BattleEvent.Kind.FOCUSED, side))
		MoveEffect.Kind.FIXED_DAMAGE:
			var target := target_side.active
			if target.pokemon.is_fainted():
				return
			if not move.typeless and _data.get_type_chart().multiplier(move.type,
					target.types_against(move.type)) == 0.0:
				var immune := _event(BattleEvent.Kind.NO_EFFECT, target_side)
				immune.move_id = move_id
				events.append(immune)
				return
			var amount := side.active.pokemon.level if effect.mode == &"level" \
				else maxi(floori(target.pokemon.hp / 2.0), 1)
			if effect.mode == &"value":
				amount = effect.amount
			elif effect.mode == &"psywave":
				amount = maxi(side.active.pokemon.level * _rng.range_int(50, 150) / 100, 1)
			var damage := _move_damage(target_side, amount, move_id, events)
			if damage.kind == BattleEvent.Kind.DAMAGE:
				_record_hit(target_side, damage.amount, move, events)
		MoveEffect.Kind.HITS, MoveEffect.Kind.CHARGE:
			pass
		MoveEffect.Kind.BIDE:
			var user := side.active
			user.clear_bide()
			user.bide_stage = 1
			user.bide_slot = _slot_of(user, move_id)
			events.append(_event(BattleEvent.Kind.BIDE_STARTED, side))
		MoveEffect.Kind.DRAIN:
			_drain_hp(effect, side, events)
		MoveEffect.Kind.TRAP:
			_trap(effect, move, side, target_side, events)
		MoveEffect.Kind.DISABLE:
			_disable(effect, move, side, target_side, events)
		MoveEffect.Kind.REST:
			_rest(move, side, events)
		MoveEffect.Kind.SELF_KO:
			pass
		MoveEffect.Kind.TELEPORT:
			_teleport(move, side, events)
		MoveEffect.Kind.COINS:
			_scatter_coins(effect, side, events)
		MoveEffect.Kind.REQUIRES_SLEEP:
			pass
		MoveEffect.Kind.FORCE_SWITCH:
			_force_out(move, side, target_side, events)
		MoveEffect.Kind.RECOIL_DAMAGE:
			_recoil_from_damage(effect, side, events)
		MoveEffect.Kind.RECHARGE:
			_start_recharge(side)
		MoveEffect.Kind.OHKO:
			_ohko(move, target_side, events)
		MoveEffect.Kind.HEAL:
			_heal(effect, move, side, events)
		MoveEffect.Kind.SCREEN:
			_raise_screen(effect, move, side, events)
		MoveEffect.Kind.CRASH, MoveEffect.Kind.COUNTER:
			pass
		MoveEffect.Kind.HAZE:
			_player.active.reset_stages()
			_foe.active.reset_stages()
			events.append(_event(BattleEvent.Kind.STATS_RESET, side))
		MoveEffect.Kind.RAGE, MoveEffect.Kind.RAMPAGE, MoveEffect.Kind.MIRROR:
			pass
		MoveEffect.Kind.WEATHER:
			_start_weather(effect, move, side, events)
		MoveEffect.Kind.WEATHER_ACCURACY:
			pass
		MoveEffect.Kind.SUBSTITUTE:
			_make_substitute(move, side, events)
		MoveEffect.Kind.ENDURE:
			_endure(move, side, events)
		MoveEffect.Kind.FREE_BINDING:
			_free_binding(side, events)
		MoveEffect.Kind.OMNIBOOST:
			_omniboost(effect, side, events)
		MoveEffect.Kind.LOCK_ON:
			side.active.lock_on_target = target_side.active
			events.append(_event(BattleEvent.Kind.LOCKED_ON, side))
		MoveEffect.Kind.FORESIGHT:
			target_side.active.identified = true
			events.append(_event(BattleEvent.Kind.IDENTIFIED, target_side))
		MoveEffect.Kind.TRANSFORM:
			_transform(move, side, target_side, events)
		MoveEffect.Kind.CONVERSION, MoveEffect.Kind.CONVERSION_2:
			_convert(effect, move, side, target_side, events)
		MoveEffect.Kind.MEAN_LOOK:
			_mean_look(move, side, target_side, events)
		MoveEffect.Kind.PERISH_SONG:
			_perish_song(move, side, events)
		MoveEffect.Kind.CURSE:
			_curse(move, side, target_side, events)
		MoveEffect.Kind.ENCORE:
			_encore(move, side, target_side, events)
		MoveEffect.Kind.DESTINY_BOND:
			side.active.destiny_bond = true
			events.append(_event(BattleEvent.Kind.DESTINY_BOND_SET, side))
		MoveEffect.Kind.PSYCH_UP:
			side.active.copy_stages_from(target_side.active)
			events.append(_event(BattleEvent.Kind.STATS_COPIED, side))
		MoveEffect.Kind.HEAL_BELL:
			_heal_bell(move, side, events)
		MoveEffect.Kind.BATON_PASS:
			_baton_pass(move, side, events)
		MoveEffect.Kind.LOW_HP_POWER, MoveEffect.Kind.ROLLOUT, MoveEffect.Kind.FALSE_SWIPE, \
				MoveEffect.Kind.PURSUIT, MoveEffect.Kind.BEAT_UP, MoveEffect.Kind.DELAYED_HIT, \
				MoveEffect.Kind.SLEEP_ONLY, MoveEffect.Kind.MIRROR_COAT:
			pass


## Effet [code]confusion[/code] (jalon 11) sur le Pokémon de [param target_side] : comme un
## statut (cible K.O. → rien ; chance tirée ; refus annoncé seulement par une capacité de
## statut : CONFUSION_UNCHANGED), 1 à 4 tours tirés (roll(4)) : CONFUSED.
func _confuse(effect: MoveEffect, move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target.pokemon.is_fainted():
		return
	if effect.chance < 100 and _rng.roll(100) > effect.chance:
		return
	if _safeguarded(move, target_side, events):
		return
	if target.is_confused():
		if not move.is_damaging():
			var unchanged := _event(BattleEvent.Kind.CONFUSION_UNCHANGED, target_side)
			unchanged.move_id = move.id
			events.append(unchanged)
		return
	target.confusion_turns = _rng.range_int(CONFUSION_MIN_TURNS, CONFUSION_MAX_TURNS)
	var confused := _event(BattleEvent.Kind.CONFUSED, target_side)
	confused.move_id = move.id
	events.append(confused)


## Effet [code]status[/code] (jalon 9 §2.1.2) sur le Pokémon de [param target_side]. Capacité
## de statut (Poudre Toxik) : immunité → NO_EFFECT, statut déjà présent → STATUS_UNCHANGED.
## Effet secondaire d'une attaque (Dard-Venin) : cible K.O. → rien (aucun tirage, comme les
## niveaux de statistiques) ; sinon roll(100) si [member MoveEffect.chance] < 100, puis un refus
## est silencieux. Réussite : le statut est posé, STATUS_INFLICTED.
func _inflict_status(effect: MoveEffect, move: MoveData, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target.pokemon.is_fainted():
		return
	if effect.chance < 100 and _rng.roll(100) > effect.chance:
		return
	if _safeguarded(move, target_side, events):
		return
	# Capacité de statut sans effet sur le type de la cible (Cage-Éclair sur Sol, jalon 11 [D]).
	if not move.is_damaging() and not move.typeless \
			and _data.get_type_chart().multiplier(move.type, target.types) == 0.0:
		var no_effect := _event(BattleEvent.Kind.NO_EFFECT, target_side)
		no_effect.move_id = move.id
		events.append(no_effect)
		return
	var check := StatusRules.can_inflict(effect.status, target.pokemon, target.types)
	# Johto, lot 1 : personne n'est gelé au soleil (refus silencieux, comme une immunité).
	if effect.status == StatusRules.FREEZE and WeatherRules.prevents_freeze(_field.weather):
		check = StatusRules.Inflict.IMMUNE
	if check == StatusRules.Inflict.OK:
		StatusRules.apply(effect.status, target.pokemon, _rng)
		# Jalon 23 (T18) : poison grave (Toxik) sur le combattant, compteur à zéro.
		target.toxic = effect.toxic
		target.toxic_counter = ToxicRules.reset_counter()
		var inflicted := _event(BattleEvent.Kind.STATUS_INFLICTED, target_side)
		inflicted.status = StatusRules.TOXIC if effect.toxic else effect.status
		events.append(inflicted)
		return
	if move.is_damaging():
		return
	if check == StatusRules.Inflict.IMMUNE:
		var immune := _event(BattleEvent.Kind.NO_EFFECT, target_side)
		immune.move_id = move.id
		events.append(immune)
	elif check == StatusRules.Inflict.ALREADY and target.pokemon.status == effect.status:
		var unchanged := _event(BattleEvent.Kind.STATUS_UNCHANGED, target_side)
		unchanged.move_id = move.id
		unchanged.status = target.pokemon.status
		events.append(unchanged)
	elif check == StatusRules.Inflict.ALREADY:
		_append_failed(_foe if target_side == _player else _player, move.id, events)


## La capacité [param move_id] du lanceur ([param side]) échoue : FAILED (« Mais ça échoue ! »).
func _append_failed(side: BattleSide, move_id: StringName, events: Array[BattleEvent]) -> void:
	var failed := _event(BattleEvent.Kind.FAILED, side)
	failed.move_id = move_id
	events.append(failed)


func _append_missed(side: BattleSide, move_id: StringName, events: Array[BattleEvent]) -> void:
	var missed := _event(BattleEvent.Kind.MOVE_MISSED, side)
	missed.move_id = move_id
	events.append(missed)


## Fin du combat si un camp n'a plus de Pokémon valide. Le joueur sans Pokémon valide perd
## **toujours**, même si l'adversaire tombe dans le même coup (J15 T24, Rouge/Bleu : la défaite
## l'emporte ; contrecoup de Lutte, Destruction / Explosion des deux côtés, confusion…) : une
## victoire implique donc toujours un Pokémon valide dans l'équipe du joueur.
func _check_end(events: Array[BattleEvent]) -> void:
	if not _player.has_able():
		_finish(Outcome.LOSS, events)
	elif not _foe.has_able():
		_finish(Outcome.WIN, events)


## Met en jeu [param pokemon] pour [param side] (null : son premier Pokémon valide).
func _send_out(side: BattleSide, events: Array[BattleEvent], pokemon: Pokemon = null) -> void:
	side.send_out(pokemon if pokemon != null else side.party.first_able(), _data)
	_release_trap_of_other(side)
	# Participants (XP) : un nouvel adversaire les remet à zéro (le Pokémon du joueur en jeu,
	# s'il tient debout) ; un nouveau Pokémon du joueur s'y ajoute.
	if side == _foe:
		_participants.clear()
		if _player.active != null and not _player.active.pokemon.is_fainted():
			_participants.append(_player.active.pokemon)
	elif not _participants.has(side.active.pokemon):
		_participants.append(side.active.pokemon)
	var sent := _event(BattleEvent.Kind.SENT_OUT, side)
	sent.trainer_name = side.trainer_name
	events.append(sent)


## K.O. du Pokémon en jeu de [param side] : son statut est effacé (jalon 9, règle actuelle) ;
## un adversaire K.O. rapporte de l'XP (§2.3).
func _faint(side: BattleSide, events: Array[BattleEvent]) -> void:
	side.active.pokemon.cure_status()
	side.active.clear_charge()
	events.append(_event(BattleEvent.Kind.FAINTED, side))
	if side == _foe and _rules != null and _rules.gives_exp:
		_award_exp(side.active.pokemon, events)


## XP de [param foe] (K.O.) partagée entre les participants encore debout (Q24) ; avec le
## Multi Exp (lot 32P, [member BattleRules.exp_all]), la moitié va à toute l'équipe debout.
func _award_exp(foe: Pokemon, events: Array[BattleEvent]) -> void:
	var standing: Array[Pokemon] = []
	for pokemon: Pokemon in _participants:
		if not pokemon.is_fainted():
			standing.append(pokemon)
	if standing.is_empty():
		return
	var members: Array[Pokemon] = []
	if _rules.exp_all and _player.party != null:
		for pokemon: Pokemon in _player.party.get_all():
			# JOH0 : un œuf ne gagne pas d'XP.
			if not pokemon.is_fainted() and not pokemon.is_egg():
				members.append(pokemon)
	var shares := ExpCalc.distribute(ExpCalc.amount(foe, _data, _rules.exp_multiplier),
		standing, members, _rules.exp_all)
	for pokemon: Pokemon in shares:
		_grant_exp(pokemon, shares[pokemon], events)


## Donne [param amount] XP à [param pokemon] et écrit les événements : une tranche
## EXP_GAINED par niveau traversé, LEVEL_UP, puis MOVE_LEARNED ou MOVE_FORGET_OFFERED pour
## chaque capacité de ce niveau.
func _grant_exp(pokemon: Pokemon, amount: int, events: Array[BattleEvent]) -> void:
	var species := _data.get_species(pokemon.species_id)
	if species == null or amount <= 0:
		return
	var rate := species.growth_rate
	# XP réellement gagnée (plafonnée au niveau 100).
	var total := mini(amount, ExpCurve.exp_for_level(rate, ExpCurve.MAX_LEVEL)
		- pokemon.experience)
	var remaining := total
	while remaining > 0:
		var gained := remaining
		if pokemon.level < ExpCurve.MAX_LEVEL:
			# Au moins 1 : une XP incohérente (déjà au-delà du seuil) ne bloque pas la boucle.
			gained = clampi(ExpCurve.exp_for_level(rate, pokemon.level + 1)
				- pokemon.experience, 1, remaining)
		var slice := _pokemon_event(BattleEvent.Kind.EXP_GAINED, BattleEvent.SideId.PLAYER,
			pokemon)
		slice.amount = total if remaining == total else 0
		slice.exp_from = ExpCalc.progress(pokemon, _data)
		var span := ExpCalc.level_span(pokemon, _data)
		slice.exp_points_from = span.x
		slice.exp_points_need = span.y
		var steps := pokemon.gain_exp(gained, _data)
		remaining -= gained
		slice.exp_to = 1.0 if not steps.is_empty() else ExpCalc.progress(pokemon, _data)
		slice.exp_points_to = span.y if not steps.is_empty() \
			else ExpCalc.level_span(pokemon, _data).x
		events.append(slice)
		for step: LevelUp in steps:
			var level_up := _pokemon_event(BattleEvent.Kind.LEVEL_UP, BattleEvent.SideId.PLAYER,
				pokemon)
			level_up.stat_gains = step.stat_gains.duplicate()
			# La barre du nouveau niveau (bilan) : là où elle repart, sur combien de points.
			var next_span := ExpCalc.level_span(pokemon, _data)
			level_up.exp_from = ExpCalc.progress(pokemon, _data)
			level_up.exp_points_from = next_span.x
			level_up.exp_points_need = next_span.y
			events.append(level_up)
			for move_id: StringName in step.moves:
				_offer_move(pokemon, move_id, events)


## Capacité apprise par niveau : emplacement libre → apprise (MOVE_LEARNED) ; 4 capacités →
## MOVE_FORGET_OFFERED, rien ne change.
func _offer_move(pokemon: Pokemon, move_id: StringName, events: Array[BattleEvent]) -> void:
	var kind := BattleEvent.Kind.MOVE_LEARNED
	match pokemon.learn_move(move_id, _data):
		Pokemon.LearnResult.LEARNED:
			kind = BattleEvent.Kind.MOVE_LEARNED
		Pokemon.LearnResult.NEEDS_FORGET:
			kind = BattleEvent.Kind.MOVE_FORGET_OFFERED
		_:
			return
	var event := _pokemon_event(kind, BattleEvent.SideId.PLAYER, pokemon)
	event.move_id = move_id
	events.append(event)


## Événement sur le Pokémon en jeu de [param side], avec son état actuel.
func _event(kind: BattleEvent.Kind, side: BattleSide) -> BattleEvent:
	return _pokemon_event(kind, BattleEvent.SideId.PLAYER if side.is_player
		else BattleEvent.SideId.FOE, side.active.pokemon)


## Événement sur [param pokemon] (camp [param side_id]), avec son état actuel.
func _pokemon_event(kind: BattleEvent.Kind, side_id: BattleEvent.SideId,
		pokemon: Pokemon) -> BattleEvent:
	var event := BattleEvent.new(kind, side_id)
	event.pokemon_name = pokemon.display_name(_data)
	event.species_id = pokemon.species_id
	event.party_index = (_player if side_id == BattleEvent.SideId.PLAYER else _foe) \
		.party.index_of(pokemon)
	event.level = pokemon.level
	event.gender = pokemon.gender
	event.hp = pokemon.hp
	event.max_hp = pokemon.max_hp()
	event.status = pokemon.status
	_disguise(event)
	return event


# --- Jalon 12 : drain, piège, Entrave, Repos, Destruction (`jalon-12.md` §2.10) ----------

## Emplacement de la capacité du Pokémon du joueur bloquée par une Entrave (carte « BLOQUÉE »,
## T14), ou [constant NO_LOCK]. Elle est déjà exclue de [method get_usable_moves] et de
## [method is_legal].
func get_disabled_move() -> int:
	if _player.active == null or not _player.active.has_disabled_move():
		return NO_LOCK
	return _player.active.disabled_slot


## Vrai si le Pokémon du joueur est piégé (Ligotage…) : la fuite et le changement sont refusés
## par [method is_legal] (raison « Impossible de changer » sur les cartes de l'équipe,
## « Impossible de fuir ! » pour la fuite, sans tour perdu : la présentation ne soumet rien). Le
## remplacement après un K.O. ([method replace]) reste permis. [method can_flee] ne change pas
## (le bouton FUITE reste là ; c'est la réponse qui change).
func is_player_trapped() -> bool:
	# Regard Noir (Johto, lot 3b) retient comme un piège, sans dégâts.
	return _player.active != null and (_player.active.is_trapped()
		or _player.active.escape_source != null)


## Piège : la fuite et le changement volontaire du joueur sont refusés.
func _refused_by_trap(action: BattleAction) -> bool:
	return is_player_trapped() and (action.kind == BattleAction.Kind.RUN
		or action.kind == BattleAction.Kind.SWITCH)


## Entrave : la capacité choisie a été bloquée plus tôt dans ce tour (le lanceur de l'Entrave a
## agi d'abord) → MOVE_DISABLED, rien n'est lancé, aucun PP. Vrai si l'action s'arrête là.
func _blocked_by_disable(side: BattleSide, action: BattleAction,
		events: Array[BattleEvent]) -> bool:
	var user := side.active
	if not user.has_disabled_move() or action.move_index != user.disabled_slot:
		return false
	var blocked := _event(BattleEvent.Kind.MOVE_DISABLED, side)
	blocked.move_id = user.moves[user.disabled_slot].move_id
	events.append(blocked)
	return true


## Drain (Vampirisme) : le lanceur récupère [member MoveEffect.fraction] des dégâts portés (au
## moins 1, plafonné à ses PV max) : DRAINED_HP ; rien à PV pleins.
func _drain_hp(effect: MoveEffect, side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active.pokemon
	if user.is_fainted() or _strike_damage <= 0:
		return
	var before := user.hp
	user.hp = mini(user.hp + maxi(floori(_strike_damage * effect.fraction), 1), user.max_hp())
	if user.hp == before:
		return
	var drained := _event(BattleEvent.Kind.DRAINED_HP, side)
	drained.amount = user.hp - before
	events.append(drained)


## Piège : la cible (debout, pas déjà piégée) l'est pour [member MoveEffect.min_turns] à
## [member MoveEffect.max_turns] fins de tour (un range_int) : TRAPPED. Déjà piégée : la capacité
## n'a fait que ses dégâts, le compteur ne change pas.
func _trap(effect: MoveEffect, move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target.pokemon.is_fainted() or target.is_trapped():
		return
	target.trap_turns = _rng.range_int(effect.min_turns, effect.max_turns)
	target.trap_move = move.id
	target.trap_fraction = effect.fraction
	target.trap_source = side.active
	var trapped := _event(BattleEvent.Kind.TRAPPED, target_side)
	trapped.move_id = move.id
	events.append(trapped)


## Piège en fin de tour (après la graine et le statut) : le Pokémon piégé de [param side] perd
## sa part de PV max (au moins 1) : TRAP_DAMAGED ; K.O. → chemin habituel ; dernière fin de
## tour → TRAP_ENDED juste après. Si le lanceur a quitté le terrain ou est K.O., le piège tombe
## sans un mot.
func _trap_damage(side: BattleSide, events: Array[BattleEvent]) -> void:
	var victim := side.active
	if not victim.is_trapped() or victim.pokemon.is_fainted():
		return
	var other_side := _foe if side == _player else _player
	if victim.trap_source != other_side.active or other_side.active.pokemon.is_fainted():
		victim.clear_trap()
		return
	var pokemon := victim.pokemon
	var damaged := _event(BattleEvent.Kind.TRAP_DAMAGED, side)
	damaged.move_id = victim.trap_move
	damaged.amount = pokemon.take_damage(maxi(floori(pokemon.max_hp() * victim.trap_fraction),
		1))
	damaged.hp = pokemon.hp
	events.append(damaged)
	victim.trap_turns -= 1
	if pokemon.is_fainted():
		_faint(side, events)
		_check_end(events)
		return
	if victim.trap_turns == 0:
		var ended := _event(BattleEvent.Kind.TRAP_ENDED, side)
		ended.move_id = victim.trap_move
		events.append(ended)
		victim.clear_trap()


## Un nouveau Pokémon de [param side] est en jeu : le Pokémon d'en face, s'il était piégé par
## l'ancien, est libéré (sans phrase).
func _release_trap_of_other(side: BattleSide) -> void:
	var other := (_foe if side == _player else _player).active
	if other != null and other.is_trapped() and other.trap_source != side.active:
		other.clear_trap()
	# Regard Noir : il ne retient plus personne quand son lanceur quitte le terrain.
	if other != null and other.escape_source != null and other.escape_source != side.active:
		other.escape_source = null


## Entrave : bloque la dernière capacité lancée par la cible pour [member MoveEffect.min_turns]
## fins de tour (celle de l'Entrave comprise) : MOVE_DISABLED. Échoue (FAILED) si elle n'a encore
## rien lancé, a déjà une capacité bloquée, ou est en pleine Patience ou en pleine charge (J14).
func _disable(effect: MoveEffect, move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target.pokemon.is_fainted():
		return
	var slot := target.last_move_slot
	if slot < 0 or slot >= target.moves.size() or target.has_disabled_move() \
			or target.is_action_locked():
		_append_failed(side, move.id, events)
		return
	target.disabled_slot = slot
	target.disabled_turns = effect.min_turns
	var disabled := _event(BattleEvent.Kind.MOVE_DISABLED, target_side)
	disabled.move_id = target.moves[slot].move_id
	events.append(disabled)


## Entrave en fin de tour : une fin de tour de moins ; à zéro, DISABLE_ENDED.
func _disable_countdown(side: BattleSide, events: Array[BattleEvent]) -> void:
	var battler := side.active
	if not battler.has_disabled_move() or battler.pokemon.is_fainted():
		return
	battler.disabled_turns -= 1
	if battler.disabled_turns > 0:
		return
	var ended := _event(BattleEvent.Kind.DISABLE_ENDED, side)
	ended.move_id = battler.moves[battler.disabled_slot].move_id
	events.append(ended)
	battler.clear_disable()


## Repos ([method StatusRules.apply_rest]) : RESTED, ou FAILED à PV pleins ou déjà endormi.
func _rest(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active.pokemon
	var before := user.hp
	if not StatusRules.apply_rest(user):
		_append_failed(side, move.id, events)
		return
	var rested := _event(BattleEvent.Kind.RESTED, side)
	rested.amount = user.hp - before
	events.append(rested)


## Destruction, Explosion : si [param move] porte SELF_KO, le lanceur (qui a pu agir) perd ses
## derniers PV après la capacité, même ratée ou sans effet : SELF_KO, puis le FAINTED de la cible
## si elle tombe (XP : le lanceur, à 0 PV, n'en reçoit pas), puis le sien. Si les deux derniers
## Pokémon tombent ensemble, le joueur perd (J15 T24). Vrai si la capacité en porte un.
func _self_ko(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> bool:
	if move.effect_of(MoveEffect.Kind.SELF_KO) == null:
		return false
	var user := side.active.pokemon
	var self_ko := _event(BattleEvent.Kind.SELF_KO, side)
	self_ko.amount = user.take_damage(user.hp)
	self_ko.hp = user.hp
	events.append(self_ko)
	if target_side.active.pokemon.is_fainted():
		_faint(target_side, events)
	_faint(side, events)
	_check_end(events)
	return true


# --- Jalon 14 : « charge puis frappe » ([ChargeRules]) et Téléport --------------------------

## Tour 1 d'une capacité CHARGE (après MOVE_USED, PP dépensé) : la charge commence
## (CHARGE_STARTED, invulnérable si l'effet le dit), aucun dégât. Faux si [param move] n'a pas
## d'effet CHARGE (rien n'est fait).
func _start_charge(side: BattleSide, action: BattleAction, move: MoveData,
		events: Array[BattleEvent]) -> bool:
	var effect := move.charge_effect()
	if effect == null or action.move_index == BattleAction.STRUGGLE \
			or WeatherRules.skips_charge(move, _field.weather):
		return false
	side.active.charge_slot = action.move_index
	side.active.invulnerable = effect.invulnerable
	var started := _event(BattleEvent.Kind.CHARGE_STARTED, side)
	started.move_id = move.id
	events.append(started)
	if effect.stat_up != &"":
		# Coud'Krâne (passe systèmes 2) : +1 niveau au tour de charge.
		var applied := side.active.change_stage(effect.stat_up, 1)
		var changed := _event(BattleEvent.Kind.STAT_CHANGED if applied != 0
			else BattleEvent.Kind.STAT_UNCHANGED, side)
		changed.stat = effect.stat_up
		changed.stages = applied if applied != 0 else 1
		changed.stage = side.active.get_stage(effect.stat_up)
		events.append(changed)
	return true


## Tour 2 : le Pokémon de [param side] sort de sa charge pour frapper (CHARGE_RELEASED, état
## effacé). Faux s'il ne chargeait rien.
func _release_charge(side: BattleSide, events: Array[BattleEvent]) -> bool:
	var user := side.active
	if not user.is_charging():
		return false
	var released := _event(BattleEvent.Kind.CHARGE_RELEASED, side)
	released.move_id = user.moves[user.charge_slot].move_id
	user.clear_charge()
	events.append(released)
	return true


## Charge rompue au tour 2 (s'il en avait une) : CHARGE_BROKEN, sauf s'il est K.O. (le K.O.
## suffit) ; rien n'est frappé.
func _break_charge(side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	if user == null or not user.is_charging():
		return
	var move_id := user.moves[user.charge_slot].move_id
	user.clear_charge()
	if not user.pokemon.is_fainted():
		var broken := _event(BattleEvent.Kind.CHARGE_BROKEN, side)
		broken.move_id = move_id
		events.append(broken)


## La cible de [param target_side], invulnérable, évite [param move] : DODGED (le PP est déjà
## dépensé), rien d'autre. Faux sinon.
func _dodged(target_side: BattleSide, move: MoveData, events: Array[BattleEvent]) -> bool:
	if not ChargeRules.dodges(target_side.active, move):
		return false
	var dodged := _event(BattleEvent.Kind.DODGED, target_side)
	dodged.move_id = move.id
	events.append(dodged)
	return true


## Ball lancée sur un sauvage invulnérable : BALL_BLOCKED à la place du lancer (la Ball est
## déjà retirée par le directeur), puis l'adversaire joue son tour. Faux sinon.
func _ball_blocked(item: ItemData, events: Array[BattleEvent]) -> bool:
	if not _foe.active.invulnerable:
		return false
	var blocked := _event(BattleEvent.Kind.BALL_BLOCKED, _foe)
	blocked.item_id = item.id
	blocked.item_name = item.name
	events.append(blocked)
	_foe_turn_alone(events)
	return true


## Téléport (après MOVE_USED) : contre un Dresseur, NOTHING_HAPPENED ; lanceur piégé (J12,
## Ligotage…) : FAILED (« Mais ça échoue ! »), le combat continue ; sinon, en combat sauvage,
## TELEPORTED puis la fin du combat (FLED pour le joueur, FOE_FLED pour le sauvage).
func _teleport(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	if _rules == null or not _rules.wild:
		events.append(_event(BattleEvent.Kind.NOTHING_HAPPENED, side))
		return
	if side.active.is_trapped():
		_append_failed(side, move.id, events)
		return
	events.append(_event(BattleEvent.Kind.TELEPORTED, side))
	_finish(Outcome.FLED if side == _player else Outcome.FOE_FLED, events)


## Jackpot (jalon 15) : pièces de [param effect] éparpillées par le lanceur de [param side] ;
## seulement celles du joueur (COINS_SCATTERED, [member BattleEvent.amount]).
func _scatter_coins(effect: MoveEffect, side: BattleSide, events: Array[BattleEvent]) -> void:
	var amount := _purse.add(side.active.pokemon.level, effect.per_level, side == _player)
	if amount <= 0:
		return
	var scattered := _event(BattleEvent.Kind.COINS_SCATTERED, side)
	scattered.amount = amount
	events.append(scattered)


# --- Jalon 19 : Dévorêve, Hurlement, Bélier, Ultralaser ------------------------------------

## Dévorêve : la capacité [param move] (effet REQUIRES_SLEEP) rate si la cible ne dort pas
## (MOVE_MISSED, PP déjà dépensé, aucun tirage). Vrai si l'action s'arrête là.
func _misses_awake_target(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> bool:
	if move.effect_of(MoveEffect.Kind.REQUIRES_SLEEP) == null \
			or target_side.active.pokemon.status == StatusRules.SLEEP:
		return false
	_append_missed(side, move.id, events)
	return true


## Hurlement. Combat sauvage : la cible s'enfuit (SCARED_AWAY), le combat s'arrête sans XP ni
## capture (FOE_FLED, ou FLED quand c'est le Pokémon du joueur qui est chassé). Contre un
## Dresseur : [method _force_switch].
func _force_out(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	if target_side.active.pokemon.is_fainted():
		return
	if _rules != null and _rules.wild:
		var scared := _event(BattleEvent.Kind.SCARED_AWAY, target_side)
		scared.move_id = move.id
		events.append(scared)
		_finish(Outcome.FOE_FLED if target_side == _foe else Outcome.FLED, events)
		return
	_force_switch(move, side, target_side, events)


## Hurlement en combat de Dresseur. **Décision de Kevin du 2026-10-16** (2e génération ; en
## Rouge/Bleu, `SwitchAndTeleportEffect` échoue : « IsUnaffectedText ») : la cible quitte le
## terrain (FORCED_OUT) et un Pokémon apte de sa réserve, tiré au hasard (pick_index ; aucun
## tirage s'il n'y en a qu'un), entre (SENT_OUT) ; vaut pour les deux camps, le joueur ne choisit
## pas. Aucun autre Pokémon apte : FAILED.
func _force_switch(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var reserve: Array[Pokemon] = []
	for i: int in target_side.party.size():
		var pokemon := target_side.party.get_at(i)
		if pokemon != null and not pokemon.is_fainted() \
				and pokemon != target_side.active.pokemon:
			reserve.append(pokemon)
	if reserve.is_empty():
		_append_failed(side, move.id, events)
		return
	var chosen := reserve[0] if reserve.size() == 1 else reserve[_rng.pick_index(reserve.size())]
	var forced := _event(BattleEvent.Kind.FORCED_OUT, target_side)
	forced.move_id = move.id
	forced.trainer_name = target_side.trainer_name
	events.append(forced)
	_send_out(target_side, events, chosen)


## Bélier, Damoclès, Sacrifice : le lanceur perd [member MoveEffect.fraction] des dégâts portés
## (au moins 1) : RECOIL, même si la cible est tombée. Rien si aucun dégât n'a été porté.
func _recoil_from_damage(effect: MoveEffect, side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var user := side.active.pokemon
	if user.is_fainted() or _strike_damage <= 0:
		return
	var recoil := _event(BattleEvent.Kind.RECOIL, side)
	recoil.amount = user.take_damage(maxi(floori(_strike_damage * effect.fraction), 1))
	recoil.hp = user.hp
	events.append(recoil)


## Ultralaser a touché : le lanceur se reposera au tour suivant (action imposée,
## [method Battler.is_action_locked]). **Décision de Kevin du 2026-10-16** (2e génération ; en
## Rouge/Bleu, pas de repos si la cible tombe) : même après un K.O.
func _start_recharge(side: BattleSide) -> void:
	var user := side.active
	if user.pokemon.is_fainted() or user.last_move_slot < 0:
		return
	user.recharge_slot = user.last_move_slot


## Tour de repos d'Ultralaser : RECHARGING, le tour est perdu (ni MOVE_USED, ni PP, ni tirage).
## Vrai si le Pokémon de [param side] se reposait.
func _recharge_turn(side: BattleSide, events: Array[BattleEvent]) -> bool:
	var user := side.active
	if not user.is_recharging():
		return false
	user.recharge_slot = -1
	events.append(_event(BattleEvent.Kind.RECHARGING, side))
	return true


# --- Jalon 19 : mode SPECTRE (`jalon-19.md` §2.3, dossier 22 §6.2) -------------------------

## Masque [param event] s'il concerne le camp adverse d'un combat SPECTRE ([GhostDisguise]) ;
## rien hors mode spectre.
func _disguise(event: BattleEvent) -> void:
	if _rules != null and _rules.ghost:
		GhostDisguise.mask(event)


## Tour du Pokémon du joueur qui a choisi une capacité en combat SPECTRE : endormi ou gelé, il
## passe d'abord son contrôle ([method StatusRules.check_act] : STATUS_PREVENTED et rien
## d'autre, ou STATUS_ENDED puis la peur) ; sinon (paralysie, confusion, aucun statut) la peur
## seule, sans tirage, sans PP, sans décompte de la confusion [D] : GHOST_SCARED.
func _ghost_scare(side: BattleSide, events: Array[BattleEvent]) -> void:
	var pokemon := side.active.pokemon
	_acted.append(side.active)
	var status := pokemon.status
	if not GhostRule.fear_applies(status):
		var act := StatusRules.check_act(pokemon, _rng)
		if act == StatusRules.Act.WOKE_UP or act == StatusRules.Act.THAWED:
			var ended := _event(BattleEvent.Kind.STATUS_ENDED, side)
			ended.status = status
			events.append(ended)
		elif StatusRules.prevents_action(act):
			var prevented := _event(BattleEvent.Kind.STATUS_PREVENTED, side)
			prevented.status = status
			events.append(prevented)
			return
	events.append(_event(BattleEvent.Kind.GHOST_SCARED, side))


# --- Jalon 30 : capacités de la Ligue (Q30-3, décision de Kevin du 2026-10-22) ----------------
#
# Règles [D] (`jalon-30.md` §10.6) :
# - Frénésie (RAGE, règle de la 2e génération) : tant que le lanceur relance Frénésie, chaque coup
#   direct reçu monte son Attaque d'un niveau (STAT_CHANGED) ; lancer autre chose y met fin. RB
#   (bloqué sur Frénésie jusqu'à la fin du combat) n'est pas repris.
# - Mania, Danse Fleur (RAMPAGE, RB) : 2 ou 3 tours d'affilée (range_int, tiré au premier),
#   action imposée sans PP ; à la fin, le lanceur est confus de fatigue (CONFUSED, en fin de tour,
#   1 à 4 tours) s'il ne l'est pas déjà. Interrompue (statut, apeurement, confusion, Entrave) :
#   elle s'arrête, sans confusion.
# - Mimique (MIRROR, RB) : MOVE_USED « Mimique », puis MOVE_USED de la capacité copiée (dernière
#   lancée par la cible), jouée comme si le lanceur la connaissait (sans PP). Échec (FAILED) si la
#   cible n'a rien lancé, a lancé Mimique, ou une capacité liée à son emplacement (charge,
#   Patience, Mania, Ultralaser).
# - Riposte, Pied Sauté, Pied Voltige : codés par le J27 (commit 865c97e7), pas ici.

## Capacités que Mimique refuse de copier : liées à un emplacement du lanceur.
const _MIRROR_EXCLUDED: Array[MoveEffect.Kind] = [MoveEffect.Kind.CHARGE, MoveEffect.Kind.BIDE,
	MoveEffect.Kind.RAMPAGE, MoveEffect.Kind.RECHARGE, MoveEffect.Kind.MIRROR,
	MoveEffect.Kind.ROLLOUT]


## Mimique : la capacité copiée (MOVE_USED ajouté), ou null (FAILED ajouté).
func _mirrored_move(side: BattleSide, target_side: BattleSide, mirror: MoveData,
		used: BattleEvent, events: Array[BattleEvent]) -> MoveData:
	var copied_id := target_side.active.last_move_id
	var copied := _data.get_move(copied_id) if copied_id != &"" else null
	var refused := copied == null or copied_id == STRUGGLE_ID
	if not refused:
		for kind: MoveEffect.Kind in _MIRROR_EXCLUDED:
			if copied.effect_of(kind) != null:
				refused = true
	if refused:
		_append_failed(side, mirror.id, events)
		return null
	var echo := _event(BattleEvent.Kind.MOVE_USED, side)
	echo.move_id = copied.id
	echo.pp = used.pp
	events.append(echo)
	return copied


## Mania : premier tour → 2 ou 3 tours imposés ; tours suivants → décompte ; le dernier tour
## marque la fatigue (confusion en fin de tour, [method _rampage_fatigue]).
func _advance_rampage(side: BattleSide, action: BattleAction, move: MoveData,
		rampaging: bool) -> void:
	var user := side.active
	if rampaging:
		user.rampage_turns -= 1
		if user.rampage_turns <= 0:
			user.clear_rampage()
			user.rampage_tired = true
		return
	if move.effect_of(MoveEffect.Kind.RAMPAGE) == null \
			or action.move_index == BattleAction.STRUGGLE:
		return
	user.rampage_slot = action.move_index
	user.rampage_turns = _rng.range_int(MoveEffect.RAMPAGE_MIN_TURNS,
		MoveEffect.RAMPAGE_MAX_TURNS) - 1


## Fin de tour : le Pokémon de [param side], fatigué par sa Mania, devient confus (CONFUSED).
func _rampage_fatigue(side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	if user == null or not user.rampage_tired:
		return
	user.rampage_tired = false
	if user.pokemon.is_fainted() or user.is_confused():
		return
	user.confusion_turns = _rng.range_int(CONFUSION_MIN_TURNS, CONFUSION_MAX_TURNS)
	var confused := _event(BattleEvent.Kind.CONFUSED, side)
	confused.move_id = user.moves[user.last_move_slot].move_id \
		if user.last_move_slot >= 0 else &""
	events.append(confused)


## Frénésie : un coup direct reçu par un Pokémon en Frénésie monte son Attaque d'un niveau.
func _build_rage(target_side: BattleSide, amount: int, events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target == null or not target.raging or amount <= 0 or target.pokemon.is_fainted():
		return
	var applied := target.change_stage(&"atk", 1)
	var changed := _event(BattleEvent.Kind.STAT_CHANGED if applied != 0
		else BattleEvent.Kind.STAT_UNCHANGED, target_side)
	changed.stat = &"atk"
	changed.stages = applied if applied != 0 else 1
	changed.stage = target.get_stage(&"atk")
	events.append(changed)


# --- Attaques de Johto, lot 1 : météo ([WeatherRules], `docs/tech/attaques-johto.md` §2) ------

## Danse Pluie, Zénith, Tempête de Sable : la météo [member MoveEffect.weather] s'installe pour
## [constant WeatherRules.TURNS] fins de tour (WEATHER_STARTED) ; déjà là → FAILED.
func _start_weather(effect: MoveEffect, move: MoveData, side: BattleSide,
		events: Array[BattleEvent]) -> void:
	if _field.has_weather(effect.weather):
		_append_failed(side, move.id, events)
		return
	_field.set_weather(effect.weather, WeatherRules.TURNS)
	var started := _event(BattleEvent.Kind.WEATHER_STARTED, side)
	started.weather = effect.weather
	events.append(started)


## Fin de tour, avant tout le reste : la météo perd un tour. À zéro, WEATHER_ENDED ; sinon
## WEATHER_CONTINUES puis, dans la tempête de sable, WEATHER_DAMAGED pour chaque Pokémon touché
## (le joueur d'abord ; un K.O. suit le chemin habituel). Aucun tirage.
func _weather_tick(events: Array[BattleEvent]) -> void:
	var weather := _field.weather
	if weather == &"":
		return
	_field.weather_turns -= 1
	if _field.weather_turns <= 0:
		_field.clear_weather()
		var ended := _event(BattleEvent.Kind.WEATHER_ENDED, _player)
		ended.weather = weather
		events.append(ended)
		return
	var continues := _event(BattleEvent.Kind.WEATHER_CONTINUES, _player)
	continues.weather = weather
	events.append(continues)
	if weather != WeatherRules.SANDSTORM:
		return
	for side: BattleSide in [_player, _foe]:
		var victim := side.active
		if victim.pokemon.is_fainted() or not WeatherRules.hurt_by_sand(victim.types):
			continue
		var damaged := _event(BattleEvent.Kind.WEATHER_DAMAGED, side)
		damaged.weather = weather
		damaged.amount = victim.pokemon.take_damage(WeatherRules.sand_damage(
			victim.pokemon.max_hp()))
		damaged.hp = victim.pokemon.hp
		events.append(damaged)
		if victim.pokemon.is_fainted():
			_faint(side, events)
			_check_end(events)
			if _state == State.OVER:
				return


# --- Attaques de Johto, lot 2 : Clonage, Ténacité, Rune Protect ([GuardRules]) ----------------

## Dégâts directs [param amount] d'une capacité adverse sur le Pokémon de [param target_side]
## (coups, Riposte, Patience, dégâts fixes, K.O. en un coup). Clone en place : il encaisse
## (SUBSTITUTE_HIT, au plus ses PV ; SUBSTITUTE_BROKE s'il tombe), le Pokémon ne perd rien.
## Sinon DAMAGE ; sous Ténacité, un coup fatal laisse 1 PV (DAMAGE, puis ENDURED). L'événement
## rendu (DAMAGE ou SUBSTITUTE_HIT) est déjà dans [param events].
func _move_damage(target_side: BattleSide, amount: int, move_id: StringName,
		events: Array[BattleEvent]) -> BattleEvent:
	var target := target_side.active
	if target.has_substitute():
		var hit := _event(BattleEvent.Kind.SUBSTITUTE_HIT, target_side)
		hit.move_id = move_id
		hit.amount = mini(amount, target.substitute_hp)
		target.substitute_hp -= hit.amount
		events.append(hit)
		if target.substitute_hp <= 0:
			target.substitute_hp = 0
			events.append(_event(BattleEvent.Kind.SUBSTITUTE_BROKE, target_side))
		return hit
	var endured := target.enduring and amount >= target.pokemon.hp and target.pokemon.hp > 0
	var damage := _event(BattleEvent.Kind.DAMAGE, target_side)
	damage.move_id = move_id
	damage.amount = target.pokemon.take_damage(target.pokemon.hp - 1 if endured else amount)
	damage.hp = target.pokemon.hp
	events.append(damage)
	if endured:
		events.append(_event(BattleEvent.Kind.ENDURED, target_side))
	return damage


## Clonage : le lanceur perd [method GuardRules.substitute_cost] PV, que le clone reçoit
## (SUBSTITUTE_MADE) ; échoue (FAILED) s'il a déjà un clone ou trop peu de PV.
func _make_substitute(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	var cost := GuardRules.substitute_cost(user.pokemon.max_hp())
	if user.has_substitute() or user.pokemon.hp <= cost:
		_append_failed(side, move.id, events)
		return
	user.substitute_hp = cost
	var made := _event(BattleEvent.Kind.SUBSTITUTE_MADE, side)
	made.amount = user.pokemon.take_damage(cost)
	made.hp = user.pokemon.hp
	events.append(made)


## Ténacité : jusqu'à la fin du tour, un coup fatal laisse 1 PV (ENDURE_SET). Relancée d'affilée,
## elle réussit de moins en moins ([method GuardRules.endure_holds] ; un tirage dès la 2e) ;
## ratée : FAILED, et la série repart de zéro.
func _endure(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	if not GuardRules.endure_holds(user.endure_chain, _rng):
		user.endure_chain = 0
		_append_failed(side, move.id, events)
		return
	user.endure_chain += 1
	user.enduring = true
	events.append(_event(BattleEvent.Kind.ENDURE_SET, side))


## Rune Protect : le camp de [param target_side] est protégé des statuts et de la confusion
## venus d'en face. Vrai si [param move] est arrêtée ; une capacité de statut l'annonce
## (SAFEGUARDED), un effet secondaire se tait.
func _safeguarded(move: MoveData, target_side: BattleSide, events: Array[BattleEvent]) -> bool:
	if target_side.screen_turns(GuardRules.SAFEGUARD) <= 0:
		return false
	if not move.is_damaging():
		var guarded := _event(BattleEvent.Kind.SAFEGUARDED, target_side)
		guarded.move_id = GuardRules.SAFEGUARD
		events.append(guarded)
	return true


# --- Attaques de Johto, lot 3a : puissance et coups ([JohtoMoveRules]) -----------------------

## Capacité [param move] avec sa puissance du moment : Gigotage et Contre selon les PV du lanceur,
## Roulade selon les coups déjà portés, Poursuite doublée contre un Pokémon qui s'en va.
func _powered(move: MoveData, side: BattleSide) -> MoveData:
	var user := side.active
	if move.effect_of(MoveEffect.Kind.LOW_HP_POWER) != null:
		return move.with_power(JohtoMoveRules.low_hp_power(user.pokemon.hp,
			user.pokemon.max_hp()))
	if move.effect_of(MoveEffect.Kind.ROLLOUT) != null:
		return move.with_power(JohtoMoveRules.rollout_power(move.power, user.rollout_streak))
	if _pursuing and move.effect_of(MoveEffect.Kind.PURSUIT) != null:
		return move.with_power(move.power * JohtoMoveRules.PURSUIT_FACTOR)
	return move


## Roulade après le coup : un coup qui touche lance ou prolonge la série (action imposée,
## [constant JohtoMoveRules.ROLLOUT_TURNS] tours au plus) ; un raté ou un « sans effet » l'arrête.
func _roll_on(user: Battler, move: MoveData, struck: bool) -> void:
	if move.effect_of(MoveEffect.Kind.ROLLOUT) == null:
		return
	if not struck or user.last_move_slot < 0:
		user.clear_rollout()
		return
	user.rollout_slot = user.last_move_slot
	user.rollout_streak += 1
	if user.rollout_streak >= JohtoMoveRules.ROLLOUT_TURNS:
		user.clear_rollout()


## Vrai si [param action] du camp [param side] est une capacité Poursuite.
func _is_pursuit(side: BattleSide, action: BattleAction) -> bool:
	if action == null or action.kind != BattleAction.Kind.MOVE \
			or action.move_index == BattleAction.STRUGGLE:
		return false
	var move := _data.get_move(_move_id(side, action))
	return move != null and move.effect_of(MoveEffect.Kind.PURSUIT) != null


## Vrai si le Pokémon en jeu de [param side] connaît Poursuite (l'adversaire choisit alors avant
## le changement du joueur : tirages de l'IA plus tôt, rien d'autre ne change).
func _knows_pursuit(side: BattleSide) -> bool:
	if side.active == null or (_rules != null and _rules.ghost):
		return false
	for slot: MoveSlot in side.active.moves:
		var move := _data.get_move(slot.move_id)
		if move != null and move.effect_of(MoveEffect.Kind.PURSUIT) != null:
			return true
	return false


## Poursuite contre un Pokémon qui s'en va : l'action de [param side], puissance doublée.
func _pursue(side: BattleSide, action: BattleAction, events: Array[BattleEvent]) -> void:
	_pursuing = true
	_execute(side, action, events)
	_pursuing = false


## Tour Rapide : le lanceur se libère de son piège et de la graine de Vampigraine
## (BINDING_FREED, [member BattleEvent.move_id] : la capacité qui le retenait).
func _free_binding(side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	if user.pokemon.is_fainted():
		return
	if user.is_trapped():
		var freed := _event(BattleEvent.Kind.BINDING_FREED, side)
		freed.move_id = user.trap_move
		events.append(freed)
		user.clear_trap()
	if user.is_seeded():
		user.seed_fraction = 0.0
		var unseeded := _event(BattleEvent.Kind.BINDING_FREED, side)
		unseeded.move_id = &"leech_seed"
		events.append(unseeded)


## Pouvoir Antique : une chance (un roll(100)) de monter d'un niveau les cinq statistiques du
## lanceur ([constant JohtoMoveRules.OMNIBOOST_STATS]) : un STAT_CHANGED par statistique montée.
func _omniboost(effect: MoveEffect, side: BattleSide, events: Array[BattleEvent]) -> void:
	var user := side.active
	if user.pokemon.is_fainted():
		return
	if effect.chance < 100 and _rng.roll(100) > effect.chance:
		return
	for stat: StringName in JohtoMoveRules.OMNIBOOST_STATS:
		var applied := user.change_stage(stat, 1)
		if applied == 0:
			continue
		var changed := _event(BattleEvent.Kind.STAT_CHANGED, side)
		changed.stat = stat
		changed.stages = applied
		changed.stage = user.get_stage(stat)
		events.append(changed)


## Prescience : les dégâts sont calculés maintenant (sans tirage de précision ; mur compris) et
## frappent le Pokémon en jeu du camp visé à la fin du tour N + 2 (FORESEEN). Une vision déjà
## en route sur ce camp : FAILED ; cible immunisée : NO_EFFECT.
func _foresee(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target_side.has_future_hit() or target.pokemon.is_fainted():
		_append_failed(side, move.id, events)
		return
	var result := DamageCalc.compute(side.active, target, move, _data.get_type_chart(), _rng,
		false, _field.weather)
	if result.effectiveness == 0.0:
		var immune := _event(BattleEvent.Kind.NO_EFFECT, target_side)
		immune.move_id = move.id
		events.append(immune)
		return
	var amount := result.amount
	if not result.critical and target_side.is_screened_from(move):
		amount = maxi(amount / 2, 1)
	target_side.future_turn = _turn + JohtoMoveRules.FUTURE_TURNS
	target_side.future_damage = amount
	target_side.future_move = move.id
	var foreseen := _event(BattleEvent.Kind.FORESEEN, side)
	foreseen.move_id = move.id
	events.append(foreseen)


## Fin de tour (après la météo) : chaque vision arrivée à son tour frappe le Pokémon en jeu du
## camp (le joueur d'abord) : FUTURE_HIT puis les dégâts ([method _move_damage]) ; K.O. →
## chemin habituel. Un Pokémon déjà K.O. ne subit rien (la vision se perd).
func _future_hits(events: Array[BattleEvent]) -> void:
	for side: BattleSide in [_player, _foe]:
		if not side.has_future_hit() or _turn < side.future_turn:
			continue
		var amount := side.future_damage
		var move_id := side.future_move
		side.clear_future_hit()
		if side.active.pokemon.is_fainted():
			continue
		var hit := _event(BattleEvent.Kind.FUTURE_HIT, side)
		hit.move_id = move_id
		events.append(hit)
		_move_damage(side, amount, move_id, events)
		if side.active.pokemon.is_fainted():
			_faint(side, events)
			_check_end(events)
			if _state == State.OVER:
				return


# --- Attaques de Johto, lot 3b : états qui durent et relais ([JohtoStateRules]) ----------------

## Emplacement de [param move_id] parmi les capacités jouées par [param battler] (−1 : aucun).
func _slot_of(battler: Battler, move_id: StringName) -> int:
	for i: int in battler.moves.size():
		if battler.moves[i].move_id == move_id:
			return i
	return -1


## Encore : l'action de [param side] devient la capacité imposée (si elle a encore des PP), sauf
## Lutte et action déjà imposée (charge, Patience…).
func _encored(side: BattleSide, action: BattleAction) -> BattleAction:
	var user := side.active
	if not user.is_encored() or action.kind != BattleAction.Kind.MOVE \
			or action.move_index == BattleAction.STRUGGLE \
			or action.move_index == user.encore_slot or user.is_action_locked() \
			or user.encore_slot >= user.moves.size() or user.moves[user.encore_slot].pp <= 0:
		return action
	return BattleAction.move(user.encore_slot)


## Brume : une baisse de statistique venue d'en face ne prend pas sur [param affected_side]
## (une capacité de statut l'annonce : SAFEGUARDED « mist » ; un effet secondaire se tait).
func _misted(effect: MoveEffect, move: MoveData, affected_side: BattleSide,
		events: Array[BattleEvent]) -> bool:
	if effect.target != MoveEffect.Target.FOE or effect.stages >= 0 \
			or affected_side.screen_turns(JohtoStateRules.MIST) <= 0:
		return false
	if not move.is_damaging():
		var guarded := _event(BattleEvent.Kind.SAFEGUARDED, affected_side)
		guarded.move_id = JohtoStateRules.MIST
		events.append(guarded)
	return true


## Morphing : le lanceur prend l'espèce, les types, les statistiques (sauf PV), les niveaux et les
## capacités (5 PP) de la cible : TRANSFORMED ([member BattleEvent.species_id] : l'espèce imitée).
## Échoue (FAILED) si l'un des deux est déjà métamorphosé ou si la cible est derrière un clone.
func _transform(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var user := side.active
	var target := target_side.active
	if user.is_transformed() or target.is_transformed() or target.has_substitute() \
			or target.pokemon.is_fainted():
		_append_failed(side, move.id, events)
		return
	user.transform_into(target, target.pokemon.species_id)
	var transformed := _event(BattleEvent.Kind.TRANSFORMED, side)
	transformed.species_id = target.pokemon.species_id
	events.append(transformed)


## Conversion (les types de la cible) et Conversion 2 (un type tiré au hasard, pick_index, parmi
## ceux qui résistent à la dernière capacité de la cible) : TYPE_CHANGED. Échoue (FAILED) sans
## capacité de référence, sans type possible, ou si le lanceur a déjà ces types.
func _convert(effect: MoveEffect, move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var user := side.active
	var target := target_side.active
	var types: Array[StringName] = []
	if effect.kind == MoveEffect.Kind.CONVERSION:
		types = target.types.duplicate()
	else:
		var last := _data.get_move(target.last_move_id)
		var options: Array[StringName] = []
		if last != null and not last.typeless:
			options = JohtoStateRules.conversion_2_types(_data.get_type_chart(), last.type,
				user.types)
		if options.size() == 1:
			types.append(options[0])
		elif options.size() > 1:
			types.append(options[_rng.pick_index(options.size())])
	var same := types.size() == user.types.size()
	for type: StringName in types:
		same = same and user.types.has(type)
	if types.is_empty() or same:
		_append_failed(side, move.id, events)
		return
	user.types = types
	var changed := _event(BattleEvent.Kind.TYPE_CHANGED, side)
	changed.types = types.duplicate()
	events.append(changed)


## Regard Noir : la cible ne peut plus fuir ni changer tant que le lanceur reste en jeu
## (ESCAPE_BLOCKED) ; déjà retenue : FAILED.
func _mean_look(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target.pokemon.is_fainted():
		return
	if target.escape_source != null:
		_append_failed(side, move.id, events)
		return
	target.escape_source = side.active
	events.append(_event(BattleEvent.Kind.ESCAPE_BLOCKED, target_side))


## Requiem : chaque Pokémon en jeu sans compte en reçoit un ([constant
## JohtoStateRules.PERISH_COUNT], affiché à la fin de ce tour) : PERISH_STARTED ; personne de
## neuf : FAILED.
func _perish_song(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	var heard := false
	for each: BattleSide in [_player, _foe]:
		var battler := each.active
		if battler.pokemon.is_fainted() or battler.perish_count > 0:
			continue
		battler.perish_count = JohtoStateRules.PERISH_COUNT + 1
		heard = true
	if not heard:
		_append_failed(side, move.id, events)
		return
	events.append(_event(BattleEvent.Kind.PERISH_STARTED, side))


## Fin de tour (après le reste) : chaque compte de Requiem baisse (PERISH_COUNT,
## [member BattleEvent.amount]) ; à 0, le Pokémon tombe K.O. (le joueur d'abord).
func _perish_countdown(events: Array[BattleEvent]) -> void:
	var fell := false
	for side: BattleSide in [_player, _foe]:
		var battler := side.active
		if battler.perish_count <= 0 or battler.pokemon.is_fainted():
			continue
		battler.perish_count -= 1
		if battler.perish_count == 0:
			battler.pokemon.take_damage(battler.pokemon.hp)
		var count := _event(BattleEvent.Kind.PERISH_COUNT, side)
		count.amount = battler.perish_count
		events.append(count)
		if battler.pokemon.is_fainted():
			_faint(side, events)
			fell = true
	if fell:
		_check_end(events)


## Malédiction. Lanceur Spectre : il paie [method JohtoStateRules.curse_cost] PV (CURSE_PAID, son
## K.O. éventuel suit le chemin habituel) et la cible est maudite (CURSED ; déjà maudite :
## FAILED). Autre type : Vitesse −1, Attaque +1, Défense +1 (STAT_CHANGED / STAT_UNCHANGED).
func _curse(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var user := side.active
	if not user.types.has(JohtoStateRules.GHOST):
		for stat: StringName in JohtoStateRules.CURSE_STAGES:
			var wanted: int = JohtoStateRules.CURSE_STAGES[stat]
			var applied := user.change_stage(stat, wanted)
			var changed := _event(BattleEvent.Kind.STAT_CHANGED if applied != 0
				else BattleEvent.Kind.STAT_UNCHANGED, side)
			changed.stat = stat
			changed.stages = applied if applied != 0 else wanted
			changed.stage = user.get_stage(stat)
			events.append(changed)
		return
	var target := target_side.active
	if target.cursed or target.pokemon.is_fainted():
		_append_failed(side, move.id, events)
		return
	var paid := _event(BattleEvent.Kind.CURSE_PAID, side)
	paid.amount = user.pokemon.take_damage(JohtoStateRules.curse_cost(user.pokemon.max_hp()))
	paid.hp = user.pokemon.hp
	events.append(paid)
	target.cursed = true
	events.append(_event(BattleEvent.Kind.CURSED, target_side))


## Malédiction en fin de tour (après le piège) : le Pokémon maudit de [param side] perd ¼ de ses
## PV max (CURSE_DAMAGED) ; K.O. → chemin habituel.
func _curse_damage(side: BattleSide, events: Array[BattleEvent]) -> void:
	var battler := side.active
	if not battler.cursed or battler.pokemon.is_fainted():
		return
	var pokemon := battler.pokemon
	var hurt := _event(BattleEvent.Kind.CURSE_DAMAGED, side)
	hurt.amount = pokemon.take_damage(JohtoStateRules.curse_damage(pokemon.max_hp()))
	hurt.hp = pokemon.hp
	events.append(hurt)
	if pokemon.is_fainted():
		_faint(side, events)
		_check_end(events)


## Encore : la cible répète sa dernière capacité [constant JohtoStateRules.ENCORE_TURNS] fins de
## tour (ENCORED, [member BattleEvent.move_id]) ; échoue (FAILED) sans dernière capacité, sur une
## capacité refusée ([method JohtoStateRules.encore_allows]) ou sans PP, déjà sous Encore, ou
## pendant une action imposée.
func _encore(move: MoveData, side: BattleSide, target_side: BattleSide,
		events: Array[BattleEvent]) -> void:
	var target := target_side.active
	if target.pokemon.is_fainted():
		return
	var slot := target.last_move_slot
	var last: MoveData = null
	if slot >= 0 and slot < target.moves.size() and target.moves[slot].pp > 0:
		last = _data.get_move(target.moves[slot].move_id)
	if last == null or target.is_encored() or target.is_action_locked() \
			or not JohtoStateRules.encore_allows(last):
		_append_failed(side, move.id, events)
		return
	target.encore_slot = slot
	target.encore_turns = JohtoStateRules.ENCORE_TURNS
	var encored := _event(BattleEvent.Kind.ENCORED, target_side)
	encored.move_id = last.id
	events.append(encored)


## Encore en fin de tour : une fin de tour de moins ; à zéro (ou sans PP), ENCORE_ENDED.
func _encore_countdown(side: BattleSide, events: Array[BattleEvent]) -> void:
	var battler := side.active
	if not battler.is_encored() or battler.pokemon.is_fainted():
		return
	battler.encore_turns -= 1
	if battler.encore_turns > 0 and battler.moves[battler.encore_slot].pp > 0:
		return
	var ended := _event(BattleEvent.Kind.ENCORE_ENDED, side)
	ended.move_id = battler.moves[battler.encore_slot].move_id
	events.append(ended)
	battler.clear_encore()


## Lien du Destin : la capacité du Pokémon de [param side] vient de mettre K.O. [param target], lié
## par Lien du Destin → DESTINY_BOND_TOOK (camp de la cible), puis le lanceur perd tous ses PV
## (DAMAGE « destiny_bond ») ; les deux K.O. suivent.
func _destiny_bond(side: BattleSide, target: Battler, events: Array[BattleEvent]) -> void:
	var user := side.active
	if not target.destiny_bond or not target.pokemon.is_fainted() or user.pokemon.is_fainted():
		return
	target.destiny_bond = false
	var target_side := _foe if side == _player else _player
	events.append(_event(BattleEvent.Kind.DESTINY_BOND_TOOK, target_side))
	var taken := _event(BattleEvent.Kind.DAMAGE, side)
	taken.move_id = &"destiny_bond"
	taken.amount = user.pokemon.take_damage(user.pokemon.hp)
	taken.hp = user.pokemon.hp
	events.append(taken)


## Glas de Soin : BELL_RANG, puis chaque Pokémon de l'équipe du lanceur est soigné de son statut
## (STATUS_CURED, ancien statut ; l'équipe de réserve adverse est soignée sans un mot) ; personne à
## soigner : FAILED.
func _heal_bell(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	var patients := JohtoStateRules.bell_patients(side.party)
	if patients.is_empty():
		_append_failed(side, move.id, events)
		return
	events.append(_event(BattleEvent.Kind.BELL_RANG, side))
	var side_id := BattleEvent.SideId.PLAYER if side.is_player else BattleEvent.SideId.FOE
	for pokemon: Pokemon in patients:
		var on_field := side.active.pokemon == pokemon
		var cured_status := pokemon.cure_status()
		if on_field:
			side.active.toxic = false
			side.active.toxic_counter = ToxicRules.reset_counter()
		if not side.is_player and not on_field:
			continue
		var cured := _pokemon_event(BattleEvent.Kind.STATUS_CURED, side_id, pokemon)
		cured.status = cured_status
		cured.on_field = on_field
		events.append(cured)


## Relais : BATON_PASSED, puis le Pokémon choisi entre (SENT_OUT) et reprend niveaux, confusion,
## graine, clone, Requiem, Malédiction et Regard Noir ([method Battler.inherit_baton]). Joueur :
## la place de l'action ([member BattleAction.target]) ou la première apte ; adversaire : tirée au
## hasard (pick_index, aucun tirage s'il n'y en a qu'une). Aucun équipier apte : FAILED.
func _baton_pass(move: MoveData, side: BattleSide, events: Array[BattleEvent]) -> void:
	var reserve: Array[Pokemon] = []
	for i: int in side.party.size():
		var pokemon := side.party.get_at(i)
		if pokemon != null and not pokemon.is_fainted() and not pokemon.is_egg() \
				and pokemon != side.active.pokemon:
			reserve.append(pokemon)
	if reserve.is_empty():
		_append_failed(side, move.id, events)
		return
	var chosen := reserve[0]
	if side == _player:
		var wanted := side.party.get_at(_baton_target)
		if reserve.has(wanted):
			chosen = wanted
	elif reserve.size() > 1:
		chosen = reserve[_rng.pick_index(reserve.size())]
	var old := side.active
	var passed := _event(BattleEvent.Kind.BATON_PASSED, side)
	passed.trainer_name = side.trainer_name
	events.append(passed)
	_send_out(side, events, chosen)
	side.active.inherit_baton(old)
