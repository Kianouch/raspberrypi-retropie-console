#!/usr/bin/env bash
# restaurer-clavier.sh — remet les fichiers sauvegardés par installer-clavier.sh.
#
# Usage :  bash scripts/restaurer-clavier.sh ~/sauvegardes-clavier/<date>
# Sans argument : liste les sauvegardes disponibles.

set -euo pipefail

SAUVEGARDES="${SAUVEGARDES:-$HOME/sauvegardes-clavier}"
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

while IFS=$'\t' read -r etat nom cible; do
    case "$etat" in
        copie)
            cp -p "$dossier/$nom" "$cible"
            echo "remis : $cible"
            ;;
        absent)
            # Le fichier n'existait pas avant l'installation : on le met de côté
            # plutôt que de le supprimer.
            if [[ -e "$cible" ]]; then
                mv "$cible" "$cible.apres-installation"
                echo "n'existait pas avant : $cible renommé en $cible.apres-installation"
            fi
            ;;
    esac
done < "$dossier/MANIFEST"
echo "Restauration terminée. Relancer EmulationStation."
