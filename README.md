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
| v0.1 | 2026-12-13 - 15:15 | 🌱📦⏪ | Bases du dépôt : README, `.gitignore`, scripts de release et de rollback |

Détails dans [CHANGELOG.md](CHANGELOG.md).
