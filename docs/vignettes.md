# 🖼️ Vignettes RetroArch → EmulationStation

`scripts/convertir-vignettes.py` prend des vignettes au format RetroArch/Lakka
([libretro-thumbnails](https://github.com/libretro-thumbnails) : `<playlist>/Named_Boxarts|Named_Snaps|Named_Titles/<libellé>.png`)
et les range comme Skyscraper le fait pour EmulationStation, puis les branche dans les `gamelist.xml`.

**Par défaut, le script comble les trous et ne déplace rien.** Une balise déjà remplie (capture Skyscraper…)
reste telle quelle, et les balises `<video>` comme les fichiers vidéo ne sont **jamais** touchés : l'aperçu
vidéo quand on se promène dans la liste reste exactement comme avant (le script s'arrête s'il voyait une
balise `<video>` changer).

| Vignette | Fichier créé | Balise du gamelist (seulement si vide) |
|---|---|---|
| Jaquette (`Named_Boxarts`), écran-titre à défaut | `downloaded_media/<système>/covers/<rom>.png` | `<thumbnail>` (convention Skyscraper) |
| Capture (`Named_Snaps`), jaquette à défaut | `downloaded_media/<système>/screenshots/<rom>.png` | `<image>` |
| Écran-titre (`Named_Titles`) | `downloaded_media/<système>/marquees/<rom>.png` | `<marquee>`, seulement avec `--titre-en-marquee` |

À l'écran : un jeu qui avait déjà sa capture et sa vidéo ne change pas dans la vue détaillée (capture, puis vidéo) ;
il gagne sa jaquette là où le thème affiche `<thumbnail>` (vue grille, certains thèmes). Un jeu qui n'avait aucune
image en gagne une. `--jaquette-principale` met la jaquette en `<image>` même si une capture y était : dans la
plupart des thèmes elle s'affiche alors avant que la vidéo démarre, ou à la place de la vidéo dans ceux qui ne
montrent pas de vidéo. La vidéo, elle, reste.

Le style des chemins (`/home/pi/.emulationstation/downloaded_media/…` ou autre) est repris de ce que Skyscraper a
déjà écrit dans chaque gamelist.

## Utilisation

SD montée sur un autre Linux (partition `retropie`), simulation d'abord :

```bash
python3 scripts/convertir-vignettes.py --racine /mnt/retropie --vignettes chemin/vers/thumbnails \
    --playlists chemin/vers/playlists          # simulation : ne touche à rien
python3 scripts/convertir-vignettes.py ... --appliquer   # pour de vrai (montage rw)
```

Ou en SSH sur le Pi, en `pi`, EmulationStation quitté (il réécrit les gamelists en sortant) :

```bash
python3 scripts/convertir-vignettes.py --vignettes ~/thumbnails --appliquer
```

| Option | Effet |
|---|---|
| `--appliquer` | écrit pour de vrai (sinon simulation) |
| `--playlists DIR` | playlists `.lpl` de Lakka : apparie par nom de ROM (`mslug3.zip` = `mslug3.zip`), le plus fiable |
| `--correspondances F` | corrections à la main, `"système|rom": "libellé"` (défaut : `config/vignettes-correspondances.json`) |
| `--approche` | applique aussi les noms proches (sinon seulement proposés) |
| `--jaquette-principale` | jaquette en `<image>`, capture en `<thumbnail>`, même si déjà remplies (vidéos intactes) |
| `--titre-en-marquee` | écran-titre dans `<marquee>` quand il est vide |
| `--remplacer-fichiers` | remplace un média existant (l'ancien part dans la sauvegarde) |
| `--systemes a,b` | limite à ces systèmes RetroPie |
| `--restaurer DIR` | annule un passage (gamelists remis, fichiers créés déplacés dans `DIR/retires/`) |

## Appariement

Un jeu reçoit une vignette seulement si c'est sans ambiguïté, du plus sûr au moins sûr :
correspondance à la main → même ROM que la playlist Lakka (ou nom court entre parenthèses, « … (kotmh) ») →
même nom normalisé que la ROM ou le `<name>` → nom proche (seulement proposé sans `--approche`).
Le rapport liste les jeux restés sans vignette et les vignettes sans jeu.

Correspondances playlist → système : FBNeo → `arcade`, `fba`, `neogeo`, `mame-libretro` ; NES `nes` ; SNES `snes` ;
Game Boy `gb`, `gbc`, `gba` ; Mega Drive `megadrive`, `genesis` ; Master System `mastersystem` ; PlayStation `psx` ;
Intellivision `intellivision` ; DOOM `ports`. Seuls les systèmes qui ont un gamelist sont traités.

## Garde-fous

- Simulation par défaut ; `--racine` doit être un **point de montage** contenant `/opt/retropie`, monté en
  lecture-écriture pour `--appliquer` (refus sinon) ; sur le Pi, refus en root et si EmulationStation tourne.
- Aucune écriture hors de la racine : les liens absolus de la carte (`~/.emulationstation`) ne sont jamais suivis,
  un dossier qui pointerait ailleurs arrête tout.
- Aucun média existant n'est remplacé, aucune balise remplie n'est changée (sauf `--jaquette-principale`), jamais de `<video>`.
- Sauvegarde de chaque gamelist modifié + liste des fichiers créés dans `/home/pi/sauvegardes-vignettes/<date>/`
  de la carte. Fichiers créés au nom du propriétaire du dossier des gamelists (pi), même lancé en root.
- Relancer ne change rien si tout est déjà en place.

⚠️ Un nouveau passage de Skyscraper qui régénère les gamelists remettrait ses propres balises.
