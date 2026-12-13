#!/usr/bin/env bash
# restaurer-manettes.sh — annule installer-manettes.sh.
#
# Usage :  bash scripts/restaurer-manettes.sh ~/sauvegardes-manettes/<date>
# Sans argument : liste les sauvegardes disponibles.
#
# es_input.cfg est remis tel qu'il était. Les profils RetroArch ajoutés ne sont
# pas supprimés : ils sont déplacés dans <sauvegarde>/retires/.

set -euo pipefail

SAUVEGARDES="${SAUVEGARDES:-$HOME/sauvegardes-manettes}"
stop() { echo "ARRÊT : $*" >&2; exit 1; }

if [[ $# -eq 0 ]]; then
    echo "Sauvegardes disponibles :"
    ls -1d "$SAUVEGARDES"/*/ 2>/dev/null || echo "  aucune"
    exit 0
fi

dossier="${1%/}"
[[ "$(id -u)" -ne 0 ]] || stop "ne pas lancer en root/sudo."
[[ -r "$dossier/MANIFEST" ]] || stop "$dossier/MANIFEST introuvable."
if pgrep -f '/emulationstation/emulationstation( |$)' >/dev/null 2>&1; then
    stop "EmulationStation tourne : le quitter d'abord."
fi

mkdir -p "$dossier/retires"
while IFS=$'\t' read -r etat nom cible; do
    case "$etat" in
        copie)
            cp -p "$dossier/$nom" "$cible"
            echo "remis : $cible"
            ;;
        absent)
            if [[ -e "$cible" ]]; then
                mv "$cible" "$cible.apres-installation"
                echo "n'existait pas avant : $cible renommé en $cible.apres-installation"
            fi
            ;;
        ajout)
            if [[ -e "$cible" ]]; then
                mv "$cible" "$dossier/retires/"
                echo "retiré : $cible"
            fi
            ;;
    esac
done < "$dossier/MANIFEST"
echo "Restauration terminée (profils retirés gardés dans $dossier/retires). Relancer EmulationStation."
