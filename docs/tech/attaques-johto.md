# Attaques de Johto : effets codés (chantier du 2026-12-08)

Demande de Kevin (2026-12-08) : coder les 31 attaques dont la fiche disait « Sans effet dans le
moteur actuel » (`pending_effects` des données), puis retirer cette mention. Ordre validé par
Kevin : 1) la météo ; 2) Clonage, Ténacité, Rune Protect ; 3) le reste. Une PR par lot.

Règle générale [D] : **règles modernes** (5e génération et suivantes), comme la formule de dégâts,
les types (Acier, Ténèbres, Fée) et les lots précédents (passe systèmes 2, Q-7). Chaque écart est
noté ici. Les textes de combat nouveaux sont écrits par Claude, à relire par Kevin.

## 1. État des lots

| Lot | Attaques | État |
|---|---|---|
| 1 | Danse Pluie, Zénith, Tempête de Sable (+ Fatal-Foudre, Lance-Soleil, Synthèse, Aurore, Rayon Lune) | codé |
| 2 | Clonage, Ténacité, Rune Protect | codé |
| 3a | Gigotage, Contre, Roulade, Faux-Chage, Poursuite, Tour Rapide, Baston, Prescience, Pouvoir Antique, Ronflement, Voile Miroir, Verrouillage, Clairvoyance | codé |
| 3b | Relais, Regard Noir, Requiem, Malédiction, Encore, Morphing, Conversion, Conversion 2, Lien du Destin, Boost, Brume, Glas de Soin (+ Défense Spéc., l'objet) | codé |

Plus aucune capacité n'a de `pending_effects` ni la mention « moteur actuel » (vérifié par
`test_battle_johto_states.gd`, sur toutes les capacités des données).

Le lot 3 (25 attaques) est coupé en deux PR : 3a (puissance et coups), 3b (états qui durent et
relais).

## 2. Lot 1 : la météo

Code : `game/battle/battle_field.gd` (terrain du combat, une météo), `game/battle/weather_rules.gd`
(règles pures), `Battle._start_weather` et `Battle._weather_tick`, `DamageCalc` (paramètre
`weather`), `BattleAI` (paramètre `field`). Données : effet `weather` (Danse Pluie, Zénith,
Tempête de Sable), `weather_accuracy` (Fatal-Foudre), `heal` + `"weather": true` (Synthèse,
Aurore, Rayon Lune), `charge` + `"instant_in": "sun"` (Lance-Soleil). Tests :
`tests/unit/test_battle_weather.gd`.

Règles [D] :
- durée : 5 fins de tour, tour du lancer compris ; relancer la même météo échoue (« Mais ça
  échoue ! »), une autre la remplace pour 5 tours neufs ; la météo finit avec le combat ;
- pluie : Eau ×1,5, Feu ×0,5 ; soleil : Feu ×1,5, Eau ×0,5 (juste après la base des dégâts) ;
- tempête de sable : ⅟₁₆ des PV max en fin de tour (au moins 1) à tout Pokémon qui n'est ni Roche,
  ni Sol, ni Acier, le joueur d'abord ; Défense Spéciale des Pokémon Roche ×1,5 ;
- fin de tour : la météo passe **avant** Vampigraine, poison et pièges ; « continue » chaque tour
  où elle dure, « s'arrête » au dernier (sans dégâts de sable ce tour-là) ;
- Fatal-Foudre : ne rate jamais sous la pluie, précision 50 % au soleil ;
- Lance-Soleil : frappe sans charger au soleil, puissance ÷ 2 sous la pluie ou dans le sable ;
- Synthèse, Aurore, Rayon Lune : ½ des PV par temps clair, ⅔ au soleil, ¼ sous la pluie ou dans
  le sable ;
- soleil : aucun Pokémon n'est gelé ;
- IA : jamais la météo déjà en cours ; la météo pèse sur la note des attaques Eau, Feu,
  Fatal-Foudre et Lance-Soleil.

Textes (`data/battle/messages.json`, `weather_*`, écrits par Claude) : « Il commence à
pleuvoir ! », « Les rayons du soleil s'intensifient ! », « Une tempête de sable se lève ! » ;
« La pluie continue de tomber. », « Le soleil brille toujours. », « La tempête de sable fait
rage. » ; « La pluie s'arrête. », « Les rayons du soleil s'affaiblissent. », « La tempête de sable
se calme. » ; « {pokemon} est fouetté(e) par la tempête de sable ! ».

Non changés : les fiches de Fatal-Foudre et Lance-Soleil (textes verrouillés des J7 et J9) ne
parlent pas de la météo.

Reportés (rendu) : aucun effet visuel de pluie, de soleil ni de sable sur le décor du combat
pendant la météo (seuls les messages et l'effet de l'attaque le disent) ; pas d'indicateur de
météo sur le HUD.

## 3. Lot 2 : Clonage, Ténacité, Rune Protect

Code : `game/battle/guard_rules.gd` (règles pures), `Battle._move_damage` (tous les dégâts
directs d'une capacité adverse passent par là : coups, Riposte, Patience, dégâts fixes, K.O. en
un coup), `Battle._make_substitute`, `Battle._endure`, `Battle._safeguarded`. Données : effets
`substitute`, `endure`, `screen` « safeguard ». Tests : `tests/unit/test_battle_guards.gd`.

Règles [D] :
- Clonage : coûte ¼ des PV max (au moins 1), échoue avec un clone déjà là ou si les PV ne
  dépassent pas ce prix ; le clone encaisse les dégâts directs des capacités adverses (au plus
  ses PV, le surplus est perdu) et disparaît à 0 PV ou au changement de Pokémon ; il arrête les
  effets adverses sur la cible : baisse de statistique, statut, confusion, Vampigraine,
  apeurement, piège, Entrave ; une capacité de statut qui ne porte que ces effets échoue. Les
  coups encaissés par le clone ne comptent ni pour Riposte, ni pour Patience, ni pour Frénésie.
  La confusion (se frapper) et les dégâts de fin de tour touchent le Pokémon, pas le clone ;
- Ténacité (priorité +4) : jusqu'à la fin du tour, un coup fatal d'une capacité laisse 1 PV
  (aussi les dégâts fixes et le K.O. en un coup) ; la 2e d'affilée réussit 1 fois sur 3, la 3e
  1 sur 9…, un raté remet la série à zéro ; pas contre le poison, le sable ni la confusion ;
- Rune Protect : mur de 5 tours sur le camp (comme Protection) ; arrête les statuts durables et
  la confusion infligés par l'adversaire ; une capacité de statut l'annonce, un effet secondaire
  (Éclair, Flammèche) se tait ; la fatigue de Mania et Repos ne sont pas arrêtés ;
- IA : pas de second clone, pas de Ténacité deux fois d'affilée, aucune capacité de statut sur
  un clone qui l'arrêterait.

Textes (écrits par Claude) : « {pokemon} crée un clone ! », « Le clone encaisse les dégâts à la
place de {pokemon} ! », « Le clone de {pokemon} disparaît… », « {pokemon} se prépare à encaisser
les coups ! », « {pokemon} tient bon ! », « {pokemon} est protégé(e) par Rune Protect ! ».

Reportés (rendu) : le clone n'a pas d'image (le Pokémon reste affiché tel quel ; seuls les
messages disent que le clone encaisse).

## 4. Lot 3a : puissance et coups

Code : `game/battle/johto_move_rules.gd` (règles pures), fonctions « lot 3a » en fin de
`Battle` (`_powered`, `_roll_on`, `_pursue`, `_free_binding`, `_omniboost`, `_foresee`,
`_future_hits`), `MoveData.with_power` (copie à la puissance du moment), `Battler` (Voile Miroir,
Roulade, Verrouillage, Clairvoyance), `BattleSide` (vision de Prescience en route). Données :
une sorte d'effet par attaque (`low_hp_power`, `rollout`, `false_swipe`, `pursuit`,
`free_binding`, `beat_up`, `delayed_hit`, `omniboost`, `sleep_only`, `mirror_coat`, `lock_on`,
`foresight`). Tests : `tests/unit/test_battle_johto_power.gd`.

Règles [D] :
- Gigotage, Contre : puissance selon ⌊48 × PV / PV max⌋ : ≤ 1 → 200, ≤ 4 → 150, ≤ 9 → 100,
  ≤ 16 → 80, ≤ 32 → 40, sinon 20 ;
- Roulade : 5 tours imposés (comme Mania : ni choix, ni changement), un seul PP ; puissance 30,
  60, 120, 240, 480 ; un raté, une esquive, un « sans effet » ou un tour perdu (sommeil,
  paralysie…) arrête la série. Boul'Armure ne la double pas (pas de lien entre les deux) ;
- Faux-Chage : la cible garde au moins 1 PV (le clone, lui, encaisse tout) ;
- Poursuite : puissance doublée contre un Pokémon qui quitte le terrain, frappé **avant** de
  partir ; si le sortant tombe, le changement n'a pas lieu (le joueur choisit son remplaçant
  après le K.O.). Un adversaire qui connaît Poursuite choisit son action avant le changement du
  joueur (ses tirages viennent plus tôt, rien d'autre ne change) ;
- Tour Rapide : après le coup, le lanceur se libère du piège (Ligotage…) et de Vampigraine ;
- Baston : un coup par Pokémon de l'équipe ni K.O., ni œuf, ni atteint d'un statut (lanceur
  compris), de puissance 5 + ⌊Attaque de base / 10⌋, avec l'Attaque du lanceur ; précision au
  premier coup seulement ; échoue sans équipier en forme ;
- Prescience : dégâts calculés au lancer (sans tirage de précision, mur compris), qui frappent le
  Pokémon en jeu du camp visé à la fin du tour N + 2, après la météo ; échoue si une vision est
  déjà en route vers ce camp ; un Pokémon K.O. à ce moment ne subit rien ;
- Pouvoir Antique : 10 % de monter d'un niveau Attaque, Défense, Attaque Spéciale, Défense
  Spéciale et Vitesse (un seul tirage) ;
- Ronflement : seulement endormi (le sommeil ne l'empêche pas d'agir, il dort toujours) ;
  éveillé, il échoue et dépense son PP ;
- Voile Miroir (priorité −5) : 2 × les dégâts du dernier coup **spécial** reçu de la capacité
  adverse la plus récente, sinon il rate (comme Riposte, mais sans regarder le type de
  l'attaque) ; sans effet sur un Pokémon Ténèbres ;
- Verrouillage : la capacité suivante du lanceur contre la même cible ne tire pas sa précision
  (K.O. en un coup compris : le niveau compte toujours) ; valable une seule fois ;
- Clairvoyance : jusqu'au changement de la cible, Normal et Combat la touchent même Spectre, et
  l'esquive qu'elle a gagnée ne compte plus ;
- IA : Ronflement seulement endormi, Voile Miroir seulement après un coup spécial reçu,
  Verrouillage pas deux fois sur la même cible, Clairvoyance contre un Spectre ou une esquive
  montée ; Prescience notée × 0,5 (elle frappe plus tard), Gigotage et Contre selon les PV ;
- Métronome ne tire jamais Roulade (tours imposés), Mimique ne la copie pas.

Textes (écrits par Claude) : « {pokemon} se libère de {move} ! » (Ligotage, Vampigraine…),
« {pokemon} prévoit une attaque ! », « {pokemon} subit l'attaque Prescience ! », « {pokemon}
verrouille sa cible ! », « {pokemon} est percé(e) à jour ! ».

Reportés : la vision de Prescience n'a pas d'effet visuel à son arrivée (seuls le message et la
barre de PV).

## 5. Lot 3b : états qui durent et relais

Code : `game/battle/johto_state_rules.gd` (règles pures), fonctions « lot 3b » en fin de
`Battle`, `Battler` (capacités jouées `moves`, Morphing, Regard Noir, Requiem, Malédiction,
Encore, Lien du Destin, `inherit_baton`), `BattleViews.slot_views` et `BattleViews.party`
(paramètre `baton_pass`), `BattleDirector` (choix du Pokémon qui reçoit le Relais ; temps
`TRANSFORM` : l'image change). Données : une sorte d'effet par attaque (`transform`,
`conversion`, `conversion_2`, `mean_look`, `perish_song`, `curse`, `encore`, `destiny_bond`,
`psych_up`, `heal_bell`, `baton_pass`), Brume = `screen` « mist », Défense Spéc. = objet COMBAT
`battle_use` « mist ». Tests : `tests/unit/test_battle_johto_states.gd`.

Règles [D] :
- Morphing : le lanceur prend l'espèce affichée, les types, les statistiques (sauf les PV), les
  niveaux et les capacités de la cible, chacune à 5 PP au plus ; ces copies vivent le temps du
  combat (les capacités du Pokémon ne changent jamais, `Battler.moves`). Échoue si l'un des deux
  est déjà métamorphosé ou si la cible est derrière un clone ;
- Conversion : le lanceur prend les types de la cible (la fiche le dit, comme la 1re
  génération) ; Conversion 2 : un type tiré au hasard parmi ceux qui résistent (ou ignorent) la
  dernière capacité lancée par la cible ; les deux échouent si rien ne change ;
- Regard Noir : ni fuite ni changement tant que le lanceur reste en jeu (comme un piège, sans
  dégâts) ; Relais passe outre ;
- Requiem : chaque Pokémon en jeu sans compte en reçoit un ; « 3 » s'affiche à la fin du tour du
  chant, puis 2, 1, 0 : K.O. à la fin du 3e tour suivant ; un changement efface le compte (Relais
  le transmet). Si les deux derniers Pokémon tombent ensemble, le joueur perd (règle J15 T24) ;
- Malédiction : un Spectre paie la moitié de ses PV max et maudit la cible (¼ de ses PV max à
  chaque fin de tour, après le piège) ; un autre type : Vitesse −1, Attaque +1, Défense +1 ;
- Encore : la cible répète sa dernière capacité 3 fins de tour (seule capacité permise ; si elle
  n'a pas encore agi ce tour-là, elle la lance à la place de son choix) ; échoue sur Encore,
  Morphing, Mimique, Métronome et Lutte, sans dernière capacité ou sans PP ;
- Lien du Destin : si le lanceur est mis K.O. par la capacité de l'adversaire avant d'agir de
  nouveau, l'adversaire tombe aussi ;
- Boost : copie tous les niveaux de la cible (hausses et baisses) ;
- Brume, Défense Spéc. : 5 tours sans baisse de statistique venue d'en face (une capacité de
  statut l'annonce, un effet secondaire se tait) ;
- Glas de Soin : soigne le statut durable de toute l'équipe du lanceur (réserve comprise ; la
  réserve adverse est soignée sans un mot) ; échoue si personne n'a de statut ;
- Relais : le joueur choisit qui le reçoit (panneau ÉQUIPE, « ‹ » ramène aux actions) ;
  l'adversaire en tire un au hasard. Le suivant reprend niveaux, confusion, Puissance,
  Vampigraine, clone, Requiem, Malédiction et Regard Noir ;
- IA : chaque capacité seulement si elle peut changer quelque chose (pas de 2e Requiem, de
  Malédiction de Spectre sur ses derniers PV, d'Encore sans capacité à répéter…) ; Glas de Soin
  seulement si le lanceur a un statut, Relais seulement avec des hausses à transmettre (la
  réserve n'est pas connue de l'IA).

Textes (écrits par Claude) : « {pokemon} se métamorphose en {species} ! », « {pokemon} prend le
type {type} ! », « {pokemon} ne peut plus s'enfuir ! », « Tous les Pokémon qui entendent le chant
tomberont K.O. dans trois tours ! », « Compte à rebours de {pokemon} : {amount} ! », « {pokemon}
sacrifie ses PV pour lancer une malédiction ! », « {pokemon} est maudit(e) ! », « {pokemon} souffre
de la malédiction ! », « {pokemon} doit répéter {move} ! », « {pokemon} n'est plus sous l'effet
d'Encore ! », « {pokemon} veut entraîner son adversaire dans sa chute ! », « {pokemon} entraîne
son adversaire dans sa chute ! », « {pokemon} copie les changements de statistiques adverses ! »,
« Un carillon apaisant retentit ! », « {pokemon} passe le relais ! ». Défense Spéc. : « Protège
l'équipe des baisses de statistiques pendant cinq tours. »

Reportés : les niveaux transmis par Relais ne s'affichent pas en pastilles sur la carte du
nouveau Pokémon (le moteur les applique) ; aucune image pour la malédiction ni pour Requiem ;
`game/battle/battle.gd` approche 2 800 lignes : à découper (par exemple un module par famille
d'effets) avant tout nouveau chantier de combat.
