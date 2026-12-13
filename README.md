# 🕹️ Console RetroPie — Raspberry Pi 400

![RetroPie](https://img.shields.io/badge/RetroPie-4.8.5-red)
![Raspberry Pi](https://img.shields.io/badge/Raspberry%20Pi-400-C51A4A?logo=raspberrypi&logoColor=white)
![Raspbian](https://img.shields.io/badge/Raspbian-10%20buster-A22846)
![Licence](https://img.shields.io/badge/licence-MIT-blue)

Remettre d'aplomb une console rétro **RetroPie 4.8.5** sur **Raspberry Pi 400** (le Pi 4 caché dans un
clavier) : clavier intégré utilisable dans les menus, jeux triés, médias et looks soignés.
Ce dépôt garde les **configs et scripts**, jamais les jeux.

## ✨ Fonctionnalités

| | Quoi | État |
|---|---|---|
| 📦 | Releases datées et figées (`scripts/release.sh`) avec liens physiques | ✅ |
| ⏪ | Retour arrière en une commande (`scripts/rollback.sh`) | ✅ |
| 🧹 | `.gitignore` anti-ROMs, BIOS, vidéos, images et archives + hook anti-gros fichiers | ✅ |
| 🔍 | Inventaire en lecture seule : thème, manettes, clavier, jeux et médias par système (`scripts/inventaire-config.sh`, [doc](docs/inventaire.md)) | ✅ |
| ⌨️ | Clavier AZERTY du Pi 400 dans EmulationStation et RetroArch : diagnostic, config de référence, installation avec sauvegarde et retour arrière (`scripts/diag-clavier.sh`, `scripts/installer-clavier.sh`, [doc](docs/clavier.md)) | ✅ |
| 🎮 | Manettes classiques (Xbox, PlayStation, Switch, 8BitDo, SNES USB) prêtes au branchement, sticks arcade prioritaires (`scripts/installer-manettes.sh`, [doc](docs/manettes.md)) | ✅ |
| 🖼️ | Jaquettes et captures RetroArch/Lakka rangées pour EmulationStation et branchées dans les gamelists (`scripts/convertir-vignettes.py`, [doc](docs/vignettes.md)) | ✅ |
| 🧹 | Ménage des jeux, médias et thèmes | 🔜 |

## 🚀 Installation

```bash
git clone https://github.com/Kianouch/raspberrypi-retropie-console.git
cd raspberrypi-retropie-console
ln -s ../../scripts/pre-commit .git/hooks/pre-commit   # optionnel : bloque les fichiers > 5 Mo
scripts/release.sh "première release"                  # fige work/ dans releases/AAAA-MM-JJ_HHMM
```

Clavier, en SSH sur le Pi (utilisateur `pi`, EmulationStation quitté) :

```bash
bash scripts/diag-clavier.sh                  # comprendre (ne modifie rien)
bash scripts/installer-clavier.sh --appliquer # installer, avec sauvegarde
```

Manettes, en SSH sur le Pi (EmulationStation quitté) :

```bash
bash scripts/installer-manettes.sh              # simuler : ce qui serait ajouté, ce qui est gardé
bash scripts/installer-manettes.sh --appliquer  # ajouter, avec sauvegarde
bash scripts/identifier-manette.sh              # quelle manette est branchée, quel profil la prend
```

Le fonctionnement détaillé des releases est dans [docs/releases.md](docs/releases.md).

🙏 Merci à [RetroPie](https://retropie.org.uk/), [RetroArch](https://www.retroarch.com/) et ses [profils de manettes](https://github.com/libretro/retroarch-joypad-autoconfig) (MIT) · Licence [MIT](LICENSE).

## 📜 Changelog

| Version | Date - heure | | Quoi de neuf |
|---|---|---|---|
| 🚧 En cours | — | 🔍⌨️🎮🖼️🔧 | Inventaire, clavier AZERTY (pilote RetroArch remis en udev), manettes prêtes au branchement, jaquettes |
| [v0.1](https://github.com/Kianouch/raspberrypi-retropie-console/releases/tag/v0.1) | 2026-12-13 - 15:15 | 🌱📦⏪ | Bases du dépôt : README, `.gitignore`, scripts de release et de rollback |

<details>
<summary>📖 Tout le détail</summary>

### 🚧 En cours (non publié)

**Corrigé**
- `installer-clavier.sh` remet `input_driver = "udev"` dans `retroarch.cfg` s'il vaut autre chose (`x` : RetroArch
  ne lit pas le clavier sans bureau X), après sauvegarde ; `diag-clavier.sh` indique ce remède.
- `inventaire-config.sh` : sur une carte lue depuis un autre PC, les liens absolus sont suivis dans la carte et ne
  sont plus signalés « LIEN CASSÉ » ou « absent » à tort.

**Ajouté**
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

### 🌱 [v0.1](https://github.com/Kianouch/raspberrypi-retropie-console/releases/tag/v0.1) · 2026-12-13 - 15:15

**Ajouté**
- README en français : objectif, fonctionnalités, installation, changelog.
- `.gitignore` excluant ROMs, BIOS, vidéos, images, archives, sauvegardes, playlists et releases locales.
- `scripts/release.sh "note"` : release figée `releases/AAAA-MM-JJ_HHMM/` en lecture seule, liens physiques
  vers la précédente, symlink `current`, élagage `KEEP=3` vers `archive/` sans jamais toucher la cible de `current`.
- `scripts/rollback.sh` : repointe `current` vers la release précédente ou une release précise ; `--list`.
- `scripts/pre-commit` : hook git qui refuse les fichiers de plus de 5 Mo.
- `docs/releases.md` : fonctionnement détaillé des releases.

</details>

Source : [CHANGELOG.md](CHANGELOG.md) · toutes les [releases](https://github.com/Kianouch/raspberrypi-retropie-console/releases).
