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
| 3 | Relais, Regard Noir, Requiem, Prescience, Roulade, Gigotage, Contre, Voile Miroir, Poursuite, Tour Rapide, Faux-Chage, Malédiction, Encore, Morphing, Conversion, Conversion 2, Lien du Destin, Clairvoyance, Verrouillage, Boost, Brume, Glas de Soin, Ronflement, Pouvoir Antique, Baston | à faire |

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
