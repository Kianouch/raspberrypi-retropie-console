# Changelog

Toutes les évolutions notables de ce projet sont notées ici.
Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/), versions [SemVer](https://semver.org/lang/fr/),
dates et heures de Paris (« AAAA-MM-JJ - HH:MM »).

## [Non publié]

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

## [0.1.0] - 2026-12-13 - 15:15

### Ajouté
- README en français : objectif, fonctionnalités, installation, changelog.
- `.gitignore` excluant ROMs, BIOS, vidéos, images, archives, sauvegardes, playlists et releases locales.
- `scripts/release.sh "note"` : release figée `releases/AAAA-MM-JJ_HHMM/` en lecture seule, liens physiques
  vers la précédente, symlink `current`, élagage `KEEP=3` vers `archive/` sans jamais toucher la cible de `current`.
- `scripts/rollback.sh` : repointe `current` vers la release précédente ou une release précise ; `--list`.
- `scripts/pre-commit` : hook git qui refuse les fichiers de plus de 5 Mo.
- `docs/releases.md` : fonctionnement détaillé des releases.

[Non publié]: https://github.com/Kianouch/raspberrypi-retropie-console/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/Kianouch/raspberrypi-retropie-console/releases/tag/v0.1.0
