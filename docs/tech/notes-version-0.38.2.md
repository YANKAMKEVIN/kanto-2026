# Pokemake 0.38.2 — notes de version

Version **0.38.2** (code Android 3802), le 2026-12-02. Elle s'installe **par-dessus la 0.38.1**
(ou une 0.38.0, 0.37.x) et garde la partie en cours.

> Ne désinstalle pas le jeu pour faire la mise à jour : la sauvegarde partirait avec lui.

## Ce qui change pour toi

- **Comptoirs :** les vendeurs et hôtesses se tiennent derrière leur comptoir au lieu de sembler
  debout dessus (Grands Magasins de Céladopole et de Doublonville, Hôtel et Restaurant de
  Céladopole).
- **Arène d'Azuria :** le guide se tient derrière le pilier de l'entrée.

## Pour Kevin (technique)

| | |
|---|---|
| Depuis | RC 0.38.1, `299f46a7` |
| Contenu | devant peint des comptoirs (`PaintedFronts`, `data/world/painted_fronts.json`) |
| Contrôles | CI GitHub verte (dont `test_painted_fronts`) ; `tools/art/audit_comptoirs.py` : 0 à traiter |
| Essais | captures `tools/capture_comptoirs.gd` relues ; installée sur le S24 |
| Sauvegarde | aucun changement de format (v11) |

Paquet : `~/.pokemake/rc/0.38.2/` (APK, `manifest.json`, `SHA256SUMS`). Installation :
`docs/tech/release.md` §4.
