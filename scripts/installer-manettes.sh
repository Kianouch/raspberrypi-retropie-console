#!/usr/bin/env bash
# installer-manettes.sh — préinstalle des profils de manettes (RetroArch et
# EmulationStation) pour qu'une manette classique marche dès qu'on la branche.
#
# Par défaut, SIMULATION : rien n'est écrit, le script montre ce qu'il ferait.
#
# Usage, en SSH sur le Pi, en tant qu'utilisateur pi (pas sudo) :
#   bash scripts/installer-manettes.sh              # simulation
#   bash scripts/installer-manettes.sh --appliquer  # installe
#
# Règles :
#   - on AJOUTE seulement : aucun profil existant n'est modifié ni remplacé ;
#   - une manette déjà configurée sur la carte (sticks arcade compris) garde
#     son profil : on saute tout profil du dépôt qui a le même nom de manette
#     ou les mêmes identifiants USB (vendor:product) qu'un profil existant ;
#   - côté EmulationStation, un bloc n'est ajouté que si aucun bloc n'a déjà
#     ce nom ou ce GUID.
#
# Ce que fait --appliquer :
#   1. sauvegarde es_input.cfg dans ~/sauvegardes-manettes/<date>/ ;
#   2. copie les profils RetroArch retenus dans le dossier d'autoconfig ;
#   3. ajoute les blocs manquants à es_input.cfg.
#   Retour arrière : bash scripts/restaurer-manettes.sh ~/sauvegardes-manettes/<date>

set -euo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LIB="$ICI/lib-manettes.py"
DEPOT_RA="$ICI/../config/manettes/retroarch"
DEPOT_ES="$ICI/../config/manettes/es_input-manettes.xml"

RETROPIE="${RETROPIE_ROOT:-/opt/retropie}"
CONFIGS="$RETROPIE/configs"
ES_DIR="${ES_DIR:-$HOME/.emulationstation}"
ES_INPUT="$ES_DIR/es_input.cfg"
RA_CFG="$CONFIGS/all/retroarch.cfg"
INPUTCONF="${INPUTCONF:-$RETROPIE/supplementary/emulationstation/scripts/inputconfiguration.sh}"
SAUVEGARDES="${SAUVEGARDES:-$HOME/sauvegardes-manettes}"

appliquer=0
for arg in "$@"; do
    case "$arg" in
        --appliquer) appliquer=1 ;;
        -h|--help) sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "option inconnue : $arg" >&2; exit 2 ;;
    esac
done

stop() { echo "ARRÊT : $*" >&2; exit 1; }

# --- Garde-fous -------------------------------------------------------------
[[ "$(id -u)" -ne 0 ]] || stop "ne pas lancer en root/sudo : la config est celle de l'utilisateur pi."
[[ -d "$CONFIGS/all" ]] || stop "$CONFIGS/all introuvable : ce n'est pas une installation RetroPie."
command -v python3 >/dev/null || stop "python3 est nécessaire."
[[ -d "$ES_DIR" ]] || stop "$ES_DIR introuvable."
[[ -d "$DEPOT_RA" && -f "$DEPOT_ES" ]] || stop "profils du dépôt introuvables (config/manettes)."

# --- Dossier d'autoconfig de RetroArch -----------------------------------------
# RetroPie l'a déplacé selon les versions : retroarch-joypads/ ou
# retroarch/autoconfig/ (l'un est souvent un lien vers l'autre). On prend celui
# que retroarch.cfg désigne, sinon celui qui existe. On lit les deux pour
# repérer les manettes déjà configurées.
autoconf_cfg="$(sed -n 's/^[[:space:]]*joypad_autoconfig_dir[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p' "$RA_CFG" 2>/dev/null | tail -n 1)"
autoconf_cfg="${autoconf_cfg/#\~/$HOME}"
candidats=()
[[ -n "$autoconf_cfg" && "$autoconf_cfg" != "default" ]] && candidats+=("$autoconf_cfg")
candidats+=("$CONFIGS/all/retroarch-joypads" "$CONFIGS/all/retroarch/autoconfig")
CIBLE=""
LUS=()
for d in "${candidats[@]}"; do
    [[ -d "$d" ]] || continue
    reel="$(readlink -f "$d")"
    [[ -z "$CIBLE" ]] && CIBLE="$reel"
    [[ " ${LUS[*]-} " == *" $reel "* ]] || LUS+=("$reel")
done
[[ -n "$CIBLE" ]] || stop "aucun dossier d'autoconfig RetroArch trouvé (${candidats[*]})."
[[ -w "$CIBLE" ]] || stop "$CIBLE n'est pas modifiable par $(id -un)."

if [[ "$appliquer" -eq 1 ]] && pgrep -f '/emulationstation/emulationstation( |$)' >/dev/null 2>&1; then
    stop "EmulationStation tourne : il pourrait réécrire es_input.cfg. Le quitter (menu Start > Quit > Quit EmulationStation) puis relancer ce script."
fi

echo "Dossier d'autoconfig RetroArch : $CIBLE"
[[ "${#LUS[@]}" -gt 1 ]] && echo "Aussi lu pour repérer l'existant : ${LUS[*]:1}"
echo

# --- Plan ----------------------------------------------------------------------
plan="$(python3 -I "$LIB" plan "$DEPOT_RA" "${LUS[@]}")"
n_ajout="$(grep -c '^ajoute' <<<"$plan" || true)"
n_garde="$(grep -c '^garde' <<<"$plan" || true)"

echo "Profils RetroArch gardés tels quels sur la carte ($n_garde) :"
if [[ "$n_garde" -gt 0 ]]; then
    awk -F'\t' '$1 == "garde" { printf "  = %-45s %s\n", $3, $4 }' <<<"$plan"
else
    echo "  (aucun)"
fi
echo
echo "Profils RetroArch à ajouter ($n_ajout) :"
if [[ "$n_ajout" -gt 0 ]]; then
    awk -F'\t' '$1 == "ajoute" { printf "  + %s\n", $3 }' <<<"$plan"
else
    echo "  (aucun)"
fi
echo

es_tmp="$(mktemp)"
trap 'rm -f "$es_tmp"' EXIT
ajouts_es="$(python3 -I "$LIB" es "$ES_INPUT" "$DEPOT_ES" "$es_tmp" "$INPUTCONF")" \
    || stop "lecture de $ES_INPUT impossible (fichier invalide ?)."
n_es="$(grep -c . <<<"$ajouts_es" || true)"
echo "Blocs EmulationStation à ajouter à $ES_INPUT ($n_es) :"
if [[ "$n_es" -gt 0 ]]; then
    sed 's/^/  + /' <<<"$ajouts_es"
else
    echo "  (aucun)"
fi
echo

if [[ "$appliquer" -eq 0 ]]; then
    echo "SIMULATION : rien n'a été écrit."
    echo "Pour le faire vraiment : bash $0 --appliquer"
    exit 0
fi

if [[ "$n_ajout" -eq 0 && "$n_es" -eq 0 ]]; then
    echo "Rien à faire."
    exit 0
fi

# --- 1. Sauvegarde ---------------------------------------------------------------
horodatage="$(date +%Y-%m-%d_%H%M%S)"
dossier="$SAUVEGARDES/$horodatage"
mkdir -p "$dossier"
: > "$dossier/MANIFEST"
reel_es="$(readlink -f "$ES_INPUT" 2>/dev/null || echo "$ES_INPUT")"
if [[ -e "$reel_es" ]]; then
    cp -p "$reel_es" "$dossier/es_input.cfg" || stop "copie de $reel_es impossible"
    cmp -s "$reel_es" "$dossier/es_input.cfg" || stop "copie de $reel_es incomplète"
    printf 'copie\tes_input.cfg\t%s\n' "$reel_es" >> "$dossier/MANIFEST"
else
    printf 'absent\t-\t%s\n' "$reel_es" >> "$dossier/MANIFEST"
fi
echo "Sauvegarde : $dossier"

# --- 2. Profils RetroArch ---------------------------------------------------------
while IFS=$'\t' read -r action fichier _nom _raison; do
    [[ "$action" == "ajoute" ]] || continue
    dest="$CIBLE/$fichier"
    # Revérifié au dernier moment : on n'écrase jamais rien.
    [[ -e "$dest" ]] && { echo "  existe déjà, laissé : $dest"; continue; }
    cp "$DEPOT_RA/$fichier" "$dest"
    printf 'ajout\t-\t%s\n' "$dest" >> "$dossier/MANIFEST"
done <<<"$plan"
echo "RetroArch : $n_ajout profil(s) ajouté(s) dans $CIBLE."

# --- 3. EmulationStation ----------------------------------------------------------
if [[ "$n_es" -gt 0 ]]; then
    nouveau="$(mktemp "$(dirname "$reel_es")/.es_input.XXXXXX")"
    cp "$es_tmp" "$nouveau"
    [[ -e "$reel_es" ]] && chmod --reference="$reel_es" "$nouveau"
    mv "$nouveau" "$reel_es"
    echo "EmulationStation : $n_es bloc(s) ajouté(s) à $reel_es."
fi

echo
echo "Fait. Relancer EmulationStation (ou sudo reboot), brancher une manette, puis"
echo "vérifier avec : bash $ICI/identifier-manette.sh"
echo "Retour arrière : bash $ICI/restaurer-manettes.sh $dossier"
