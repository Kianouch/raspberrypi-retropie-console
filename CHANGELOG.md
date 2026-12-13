# Changelog

Toutes les évolutions notables de ce dépôt sont notées ici.
Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/), versions : [SemVer](https://semver.org/lang/fr/).
Dates et heures de Paris.

## [0.1.0] - 2026-12-13 - 15:30

### Ajouté
- `scripts/diag-clavier.sh` : diagnostic du clavier en lecture seule (modèle, `lsusb`,
  périphériques d'entrée, disposition, `es_input.cfg`, `retroarch.cfg`, surcharges par
  système, `autoconf.cfg`, logs) avec une liste d'anomalies.
- `config/clavier-reference.conf` : config clavier de référence pour EmulationStation et
  RetroArch, indépendante de la disposition AZERTY/QWERTY/QWERTZ.
- `scripts/installer-clavier.sh` : installation avec sauvegarde, simulation par défaut,
  recopie vers RetroArch via `inputconfiguration.sh` de RetroPie.
- `scripts/restaurer-clavier.sh` : retour arrière depuis une sauvegarde.
- `docs/clavier.md` : fonctionnement, pistes, touches, tests, ce qui reste à vérifier.

[0.1.0]: https://github.com/Kianouch/raspberrypi-retropie-console/releases/tag/v0.1.0
