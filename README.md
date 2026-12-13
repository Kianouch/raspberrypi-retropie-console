# 🕹️ Raspberry Pi RetroPie Console

![RetroPie](https://img.shields.io/badge/RetroPie-4.8.5-red)
![Raspberry Pi](https://img.shields.io/badge/Raspberry%20Pi-400-c51a4a?logo=raspberrypi&logoColor=white)
![Shell](https://img.shields.io/badge/scripts-bash-4EAA25?logo=gnubash&logoColor=white)
![Licence](https://img.shields.io/badge/licence-MIT-blue)

Scripts et configs pour remettre au propre une console rétro **Raspberry Pi 400**
sous **RetroPie** (Raspbian buster).

## ✨ Fonctionnalités

| | Quoi | Où |
|---|---|---|
| 🔍 | Diagnostic clavier en lecture seule (matériel, ES, RetroArch) | [`scripts/diag-clavier.sh`](scripts/diag-clavier.sh) |
| ⌨️ | Config clavier de référence pour EmulationStation et RetroArch | [`config/clavier-reference.conf`](config/clavier-reference.conf) |
| 💾 | Installation avec sauvegarde et simulation par défaut | [`scripts/installer-clavier.sh`](scripts/installer-clavier.sh) |
| ↩️ | Retour arrière | [`scripts/restaurer-clavier.sh`](scripts/restaurer-clavier.sh) |

## 🚀 Installation

En SSH sur le Pi, utilisateur `pi` :

```bash
git clone https://github.com/Kianouch/raspberrypi-retropie-console.git
cd raspberrypi-retropie-console
bash scripts/diag-clavier.sh                  # 1. comprendre (ne modifie rien)
bash scripts/installer-clavier.sh             # 2. simuler
bash scripts/installer-clavier.sh --appliquer # 3. installer (quitter ES avant)
```

Tout est expliqué dans [docs/clavier.md](docs/clavier.md) : pistes, touches, tests, retour arrière.

## 📜 Crédits

Codes de touches d'après [RetroPie-Setup](https://github.com/RetroPie/RetroPie-Setup) · code du dépôt sous licence [MIT](LICENSE).

## 🗒️ Changelog

| Version | Date - heure | | Quoi de neuf |
|---|---|---|---|
| 0.1.0 | 2026‑12‑13 - 15:30 | 🔍⌨️💾 | Diagnostic clavier, config de référence ES + RetroArch, installation avec sauvegarde et retour arrière |
