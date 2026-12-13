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
| ⌨️ | Clavier intégré du Pi 400 dans EmulationStation et RetroArch | 🔜 |
| 🎮 | Ménage des jeux, médias et thèmes | 🔜 |

## 🚀 Installation

```bash
git clone https://github.com/Kianouch/raspberrypi-retropie-console.git
cd raspberrypi-retropie-console
ln -s ../../scripts/pre-commit .git/hooks/pre-commit   # optionnel : bloque les fichiers > 5 Mo
scripts/release.sh "première release"                  # fige work/ dans releases/AAAA-MM-JJ_HHMM
```

Le fonctionnement détaillé des releases est dans [docs/releases.md](docs/releases.md).

🙏 Merci à [RetroPie](https://retropie.org.uk/) et [RetroArch](https://www.retroarch.com/) · Licence [MIT](LICENSE).

## 📜 Changelog

| Version | Date - heure | | Quoi de neuf |
|---|---|---|---|
| v0.1.0 | 2026-12-13 - 15:15 | 🌱📦⏪ | Bases du dépôt : README, `.gitignore`, scripts de release et de rollback |

Détails dans [CHANGELOG.md](CHANGELOG.md).
