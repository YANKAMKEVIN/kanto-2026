# Pokemake 0.38.1 — notes de version

Version **0.38.1** (code Android 3801), le 2026-12-02. Elle s'installe **par-dessus la 0.38.0**
(ou une 0.37.x) et garde la partie en cours.

> Ne désinstalle pas le jeu pour faire la mise à jour : la sauvegarde partirait avec lui.

## Ce qui change pour toi

Corrections de tes retours sur la 0.38.0 (Johto) :

- **Tour Radio :** la porte de l'ascenseur en panne ne laisse plus entrer dans le mur ; on peut
  l'examiner.
- **Toit du Grand Magasin de Doublonville :** il passe enfin à la nuit.
- **Portes fermées :** la gare de Doublonville et le poste de péage de la Route 43 disent
  pourquoi on ne peut pas entrer.
- **Sbires Rocket de Johto :** ils te repèrent de loin (8 cases), comme les autres dresseurs.
- **Souterrain :** le combat a le décor du repaire Rocket ; le panneau est sorti de sa niche.
- **Route 35 :** le poste de garde a un intérieur, avec un garde.

## Pour Kevin (technique)

| | |
|---|---|
| Depuis | RC 0.38.0, `ef390311` |
| Contenu | `e41ec7cf` (portes, ascenseur, toit, Sbires, Souterrain), `7005dcb7` (textes des portes fermées), `02d7a65b` (intérieur du poste de la Route 35) |
| Contrôles | CI GitHub verte sur `main` (dont `test_johto_retours_kevin`) |
| Essais | tests sur le Mac ; installée sur le S24 |
| Sauvegarde | aucun changement de format (v11) |

Paquet : `~/.pokemake/rc/0.38.1/` (APK, `manifest.json`, `SHA256SUMS`). Installation :
`docs/tech/release.md` §4.
