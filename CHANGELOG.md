# Changelog

Toutes les évolutions notables de ce projet sont notées ici.
Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/), versions [SemVer](https://semver.org/lang/fr/),
dates et heures de Paris (« AAAA-MM-JJ - HH:MM »).

## [Non publié]

### Corrigé
- `scripts/installer-clavier.sh` : remet `input_driver = "udev"` dans `retroarch.cfg` quand il vaut autre chose
  (`x` trouvé sur une vraie carte : RetroArch ne lit alors pas le clavier sans bureau X), après sauvegarde ;
  la simulation l'annonce. `scripts/diag-clavier.sh` indique ce remède dans son alerte.
- `scripts/inventaire-config.sh` : sur une carte lue depuis un autre PC, les liens absolus
  (`retroarch-joypads`, `~/.config/retroarch`, `~/.emulationstation`) sont suivis à l'intérieur de la carte ;
  ils ne sont plus signalés « LIEN CASSÉ » ou « absent » à tort, et un dossier vu par deux liens n'est listé qu'une fois.

### Ajouté
- `scripts/inventaire-config.sh` : inventaire en lecture seule (SSH ou SD montée `ro,noload`) du thème
  EmulationStation, de `es_input.cfg`, `retroarch.cfg`, `retroarch-joypads/`, autoconfig, layout clavier, et des
  jeux, gamelists et médias par système. Garde-fous `mountpoint -q`, refus d'un montage rw, valeurs sensibles masquées.
- `docs/inventaire.md` : utilisation et lecture du rapport.
- `scripts/diag-clavier.sh` : diagnostic du clavier en lecture seule (modèle, `lsusb`, périphériques d'entrée,
  disposition, `es_input.cfg`, `retroarch.cfg`, surcharges par système, `autoconf.cfg`, logs) avec une liste
  d'anomalies ; signale une disposition déclarée autre que `fr`.
- `config/clavier-reference.conf` : config clavier de référence pour EmulationStation et RetroArch, pensée pour
  le clavier AZERTY (lettres identiques en AZERTY et QWERTY, aucun raccourci RetroArch par défaut).
- `scripts/installer-clavier.sh` : installation avec sauvegarde, simulation par défaut, recopie vers RetroArch
  via `inputconfiguration.sh` de RetroPie ; `scripts/restaurer-clavier.sh` pour revenir en arrière.
- `docs/clavier.md` : fonctionnement, pistes, touches, tests, ce qui reste à vérifier sur la machine.
- `config/manettes/` : 53 profils RetroArch (autoconfig udev) et les blocs EmulationStation correspondants pour
  les manettes Xbox, PlayStation, Switch, 8BitDo et SNES USB génériques, avec les raccourcis RetroPie (Select = hotkey).
- `scripts/installer-manettes.sh` : ajoute les profils manquants, simulation par défaut, sauvegarde ; ne remplace
  jamais un profil existant et laisse de côté tout profil qui viserait une manette déjà configurée (sticks arcade
  prioritaires) ; `scripts/restaurer-manettes.sh` pour revenir en arrière.
- `scripts/identifier-manette.sh` : nom, identifiants USB et profil choisi de chaque manette branchée (lecture seule).
- `scripts/generer-manettes.py` : régénère les profils depuis libretro/retroarch-joypad-autoconfig.
- `docs/manettes.md` : manettes couvertes, priorité arcade, manettes SNES sans fil miadore, ce qui reste à tester.
- `scripts/convertir-vignettes.py` : range des vignettes libretro-thumbnails (format RetroArch/Lakka) dans
  `downloaded_media/<système>/{covers,screenshots}` et les branche dans les `gamelist.xml` en comblant seulement
  les balises vides (jaquette en `<thumbnail>`, capture en `<image>`) ; `<video>` et vidéos jamais touchées, l'aperçu
  vidéo en navigation reste ; `--jaquette-principale` pour mettre la jaquette en image principale. Appariement par ROM des playlists Lakka, par nom
  ou à la main (`config/vignettes-correspondances.json`). Simulation par défaut, garde `mountpoint`, aucune écriture
  hors de la carte, aucun média écrasé, sauvegarde des gamelists et `--restaurer`.
- `docs/vignettes.md` : utilisation, options, appariement et garde-fous.

## [0.1] - 2026-12-13 - 15:15

### Ajouté
- README en français : objectif, fonctionnalités, installation, changelog.
- `.gitignore` excluant ROMs, BIOS, vidéos, images, archives, sauvegardes, playlists et releases locales.
- `scripts/release.sh "note"` : release figée `releases/AAAA-MM-JJ_HHMM/` en lecture seule, liens physiques
  vers la précédente, symlink `current`, élagage `KEEP=3` vers `archive/` sans jamais toucher la cible de `current`.
- `scripts/rollback.sh` : repointe `current` vers la release précédente ou une release précise ; `--list`.
- `scripts/pre-commit` : hook git qui refuse les fichiers de plus de 5 Mo.
- `docs/releases.md` : fonctionnement détaillé des releases.

[Non publié]: https://github.com/Kianouch/raspberrypi-retropie-console/compare/v0.1...HEAD
[0.1]: https://github.com/Kianouch/raspberrypi-retropie-console/releases/tag/v0.1
