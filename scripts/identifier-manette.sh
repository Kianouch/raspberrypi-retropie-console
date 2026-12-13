#!/usr/bin/env bash
# identifier-manette.sh — dit qui est la manette branchée et quel profil la
# prend. Lecture seule : ne modifie rien.
#
# Usage, en SSH sur le Pi :  bash scripts/identifier-manette.sh
#
# Pour chaque manette : son nom exact, ses identifiants USB (vendor:product),
# le profil RetroArch choisi (et pourquoi) et si EmulationStation la connaît.
# Copier-coller la sortie suffit pour ajouter un profil au dépôt.

set -euo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RETROPIE="${RETROPIE_ROOT:-/opt/retropie}"
CONFIGS="$RETROPIE/configs"
ES_INPUT="${ES_DIR:-$HOME/.emulationstation}/es_input.cfg"

dossiers=()
for d in "$CONFIGS/all/retroarch-joypads" "$CONFIGS/all/retroarch/autoconfig"; do
    [[ -d "$d" ]] && dossiers+=("$(readlink -f "$d")")
done

python3 -I "$ICI/lib-manettes.py" connectees "$ES_INPUT" "${dossiers[@]}"

if command -v lsusb >/dev/null; then
    echo
    echo "lsusb :"
    lsusb | sed 's/^/  /'
fi
