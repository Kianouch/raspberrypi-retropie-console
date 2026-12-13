#!/usr/bin/env bash
# diag-clavier.sh — diagnostic du clavier pour RetroPie (Raspberry Pi 400).
#
# LECTURE SEULE : ce script ne modifie, ne crée et ne supprime aucun fichier.
# Il lit la configuration et affiche un rapport sur la sortie standard.
#
# Usage, en SSH sur le Pi, en tant qu'utilisateur pi (pas besoin de sudo) :
#   bash scripts/diag-clavier.sh            # rapport à l'écran
#   bash scripts/diag-clavier.sh | less -R  # pour faire défiler
#
# Le rapport ne contient ni nom de machine ni adresse IP, mais relisez-le avant
# de le partager.

set -u

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-touches.sh
source "$ICI/lib-touches.sh"

# Chemins (surchargeables pour les tests)
RETROPIE="${RETROPIE_ROOT:-/opt/retropie}"
CONFIGS="$RETROPIE/configs"
ES_DIR="${ES_DIR:-$HOME/.emulationstation}"
ES_INPUT="$ES_DIR/es_input.cfg"
RA_CFG="$CONFIGS/all/retroarch.cfg"
AUTOCONF="$CONFIGS/all/autoconf.cfg"

ALERTES=()
alerte() { ALERTES+=("$*"); }

if [[ -t 1 ]]; then G=$'\e[1m'; J=$'\e[33m'; N=$'\e[0m'; else G=""; J=""; N=""; fi
titre() { printf '\n%s== %s ==%s\n' "$G" "$*" "$N"; }
ligne() { printf '  %-28s %s\n' "$1" "$2"; }
existe() { command -v "$1" >/dev/null 2>&1; }

# valeur_ini FICHIER CLE -> valeur sans guillemets (dernière occurrence non commentée)
valeur_ini() {
    [[ -r "$1" ]] || return 0
    sed -n "s/^[[:space:]]*$2[[:space:]]*=[[:space:]]*\"\{0,1\}\([^\"]*\)\"\{0,1\}[[:space:]]*$/\1/p" "$1" | tail -n 1
}

echo "${G}Diagnostic clavier RetroPie${N} — $(date '+%Y-%m-%d %H:%M') — lecture seule"

# ---------------------------------------------------------------------------
titre "1. Machine et système"
modele="$(tr -d '\0' 2>/dev/null </proc/device-tree/model)"
ligne "Modèle" "${modele:-inconnu}"
[[ "$modele" == *"Pi 400"* ]] || alerte "Le modèle n'est pas un Pi 400 (« ${modele:-inconnu} ») : vérifier le matériel."
ligne "Système" "$(. /etc/os-release 2>/dev/null; echo "${PRETTY_NAME:-inconnu}")"
ligne "Noyau / architecture" "$(uname -r) / $(uname -m)"
rp_version="$(sed -n 's/^__version="\(.*\)"/\1/p' "$HOME/RetroPie-Setup/retropie_packages.sh" 2>/dev/null | head -n 1)"
ligne "RetroPie-Setup" "${rp_version:-introuvable dans ~/RetroPie-Setup}"
ra_bin="$RETROPIE/emulators/retroarch/bin/retroarch"
if [[ -x "$ra_bin" ]]; then
    ligne "RetroArch" "$("$ra_bin" --version 2>&1 | grep -o '[0-9]\+\.[0-9]\+\.[0-9]\+' | head -n 1)"
else
    ligne "RetroArch" "binaire introuvable ($ra_bin)"
fi
ligne "Utilisateur" "$(id -un) — groupes : $(id -Gn)"
if ! id -Gn | tr ' ' '\n' | grep -qx input; then
    alerte "L'utilisateur $(id -un) n'est pas dans le groupe « input » : RetroArch (pilote udev) risque de ne pas lire le clavier."
fi

# ---------------------------------------------------------------------------
titre "2. Clavier matériel"
if existe lsusb; then
    lsusb | sed 's/^/  /'
else
    echo "  lsusb absent (paquet usbutils)"
fi
echo
echo "  Périphériques d'entrée du noyau (/proc/bus/input/devices) :"
nb_kbd=0
if [[ -r /proc/bus/input/devices ]]; then
    while IFS=$'\t' read -r nom handlers; do
        [[ -z "$nom" ]] && continue
        printf '    - %-40s [%s]\n' "$nom" "$handlers"
        [[ "$handlers" == *kbd* ]] && nb_kbd=$((nb_kbd + 1))
    done < <(awk '
        /^N: Name=/ { sub(/^N: Name="/, ""); sub(/"$/, ""); nom = $0 }
        /^H: Handlers=/ { sub(/^H: Handlers=/, ""); sub(/ +$/, ""); print nom "\t" $0 }
    ' /proc/bus/input/devices)
else
    echo "    /proc/bus/input/devices illisible"
fi
[[ "$nb_kbd" -eq 0 ]] && alerte "Aucun périphérique « kbd » vu par le noyau : le clavier n'est pas détecté du tout."
echo
echo "  /dev/input/by-id :"
ls -l /dev/input/by-id 2>/dev/null | sed -n 's/.* \([^ ]* -> .*\)/    \1/p'
evt_ok=1
for ev in /dev/input/event*; do
    [[ -e "$ev" ]] || continue
    [[ -r "$ev" ]] || evt_ok=0
done
[[ "$evt_ok" -eq 1 ]] || alerte "Certains /dev/input/event* ne sont pas lisibles par $(id -un)."

# ---------------------------------------------------------------------------
titre "3. Disposition du clavier"
if [[ -r /etc/default/keyboard ]]; then
    grep -E '^XKB(MODEL|LAYOUT|VARIANT|OPTIONS)=' /etc/default/keyboard | sed 's/^/  /'
else
    echo "  /etc/default/keyboard absent"
fi
echo "  (Les flèches, Entrée, Maj, Échap ne dépendent pas de la disposition ;"
echo "   les lettres A/Q, Z/W, M et Y si. Voir docs/clavier.md.)"
layout="$(sed -n 's/^XKBLAYOUT="\{0,1\}\([^"]*\)"\{0,1\}/\1/p' /etc/default/keyboard 2>/dev/null)"
if [[ -n "$layout" && "$layout" != fr* ]]; then
    alerte "Disposition déclarée « $layout » alors que le clavier est AZERTY : les lettres de la console ne correspondent pas (sudo dpkg-reconfigure keyboard-configuration)."
fi

# ---------------------------------------------------------------------------
titre "4. EmulationStation"
if pgrep -f '/emulationstation/emulationstation( |$)' >/dev/null 2>&1; then
    ligne "En cours d'exécution" "oui"
else
    ligne "En cours d'exécution" "non"
fi
if [[ -L "$ES_INPUT" ]]; then
    ligne "es_input.cfg" "$ES_INPUT -> $(readlink -f "$ES_INPUT")"
else
    ligne "es_input.cfg" "$ES_INPUT"
fi

if [[ ! -e "$ES_INPUT" ]]; then
    echo "  ${J}Fichier absent${N} : ES utilise sa config clavier par défaut"
    echo "  (flèches, Entrée = A, Échap = B, F1 = Start, F2 = Select)."
    alerte "es_input.cfg absent : ES doit afficher l'écran « aucune manette configurée » au démarrage."
elif ! existe python3; then
    echo "  python3 absent, contenu brut :"
    sed 's/^/    /' "$ES_INPUT"
else
    sortie_es="$(python3 -I - "$ES_INPUT" 2>&1 <<'PY'
import sys, xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except Exception as e:
    print("ERREUR_XML", e)
    sys.exit(0)
for a in root.findall("inputAction"):
    for c in a.findall("command"):
        print("ACTION", a.get("type"), (c.text or "").strip())
for c in root.findall("inputConfig"):
    print("DEVICE", c.get("type"), c.get("deviceName"), c.get("deviceGUID"))
    for i in c.findall("input"):
        print("INPUT", c.get("type"), i.get("name"), i.get("type"), i.get("id"), i.get("value"))
PY
)"
    if grep -q '^ERREUR_XML' <<<"$sortie_es"; then
        echo "  ${J}XML invalide${N} : $(grep '^ERREUR_XML' <<<"$sortie_es" | cut -d' ' -f2-)"
        alerte "es_input.cfg n'est pas un XML valide : ES l'ignore ou le réécrit."
    else
        echo "  Périphériques configurés :"
        grep '^DEVICE' <<<"$sortie_es" | while read -r _ type nom; do
            echo "    - [$type] $nom"
        done
        if grep -q '^ACTION onfinish .*inputconfiguration.sh' <<<"$sortie_es"; then
            ligne "Action onfinish" "inputconfiguration.sh (normal)"
        else
            ligne "Action onfinish" "absente"
            alerte "es_input.cfg n'appelle pas inputconfiguration.sh : configurer le clavier dans ES ne met pas à jour RetroArch."
        fi
        if grep -q '^DEVICE keyboard' <<<"$sortie_es"; then
            echo "  Clavier dans es_input.cfg :"
            declare -A vu=()
            doublons=""
            while read -r _ _ nom type id _; do
                printf '    %-14s %-5s %-12s (id %s)\n' "$nom" "$type" "$(nom_touche "$id")" "$id"
                [[ -n "${vu[$id]:-}" ]] && doublons+=" $(nom_touche "$id") (${vu[$id]} + $nom)"
                vu[$id]="${vu[$id]:+${vu[$id]} }$nom"
            done < <(grep '^INPUT keyboard' <<<"$sortie_es")
            for requis in up down left right a b; do
                grep -q "^INPUT keyboard $requis " <<<"$sortie_es" \
                    || alerte "Entrée « $requis » absente du bloc clavier d'es_input.cfg : impossible de naviguer avec dans ES."
            done
            [[ -n "$doublons" ]] && alerte "Touches utilisées deux fois dans ES :$doublons"
        else
            echo "  ${J}Pas de bloc clavier${N} : ES utilise sa config clavier par défaut"
            echo "  (flèches, Entrée = A, Échap = B, F1 = Start, F2 = Select)."
            alerte "Pas de clavier dans es_input.cfg (ES doit alors accepter flèches + Entrée ; RetroArch, lui, n'a jamais reçu de config clavier de RetroPie)."
        fi
    fi
fi
[[ -e "$ES_DIR/es_temporaryinput.cfg" ]] && ligne "es_temporaryinput.cfg" "présent (dernière config faite dans ES)"
if [[ -r "$ES_DIR/es_log.txt" ]]; then
    echo "  es_log.txt (lignes liées aux entrées) :"
    grep -iE 'input|keyboard|joystick|config' "$ES_DIR/es_log.txt" | tail -n 15 | sed 's/^/    /'
fi

# ---------------------------------------------------------------------------
titre "5. RetroArch (configs/all/retroarch.cfg)"
if [[ ! -r "$RA_CFG" ]]; then
    echo "  ${J}$RA_CFG illisible${N}"
    alerte "retroarch.cfg global introuvable."
else
    for cle in input_driver input_joypad_driver input_keyboard_layout input_autodetect_enable \
               all_users_control_menu input_menu_swap_ok_cancel_buttons input_enable_hotkey \
               input_menu_toggle input_exit_emulator input_reset input_save_state input_load_state \
               input_menu_toggle_gamepad_combo; do
        v="$(valeur_ini "$RA_CFG" "$cle")"
        ligne "$cle" "${v:-(non défini → valeur par défaut)}"
    done
    drv="$(valeur_ini "$RA_CFG" input_driver)"
    [[ -n "$drv" && "$drv" != "udev" ]] && alerte "input_driver = « $drv » : sous RetroPie sans X, RetroArch ne lit pas le clavier ; « udev » est attendu (installer-clavier.sh --appliquer le corrige, avec sauvegarde)."
    jdrv="$(valeur_ini "$RA_CFG" input_joypad_driver)"
    [[ -n "$jdrv" && "$jdrv" != "udev" ]] && alerte "input_joypad_driver = « $jdrv » (RetroPie met « udev »)."
    hk="$(valeur_ini "$RA_CFG" input_enable_hotkey)"
    [[ -z "$hk" || "$hk" == "nul" ]] && alerte "Pas de touche hotkey dans RetroArch : ses raccourcis clavier (F1 menu, Échap quitter, Espace avance rapide…) sont actifs en permanence et peuvent gêner."

    echo
    echo "  Touches du joueur 1 :"
    declare -A ra_vu=()
    ra_doublons=""
    while IFS='=' read -r cle val; do
        cle="${cle//[[:space:]]/}"; val="${val//[[:space:]\"]/}"
        [[ -z "$val" || "$val" == "nul" ]] && continue
        printf '    %-26s %s\n' "$cle" "$val"
    done < <(grep -E '^[[:space:]]*input_player1_[a-z0-9_]+[[:space:]]*=' "$RA_CFG" | grep -vE '_(btn|axis|mbtn)[[:space:]]*=')

    # Conflits : même touche pour deux actions du joueur 1 ou deux raccourcis
    # (les raccourcis ne gênent le jeu que si aucune hotkey n'est définie).
    while IFS='=' read -r cle val; do
        cle="${cle//[[:space:]]/}"; val="${val//[[:space:]\"]/}"
        [[ -z "$val" || "$val" == "nul" ]] && continue
        [[ "$cle" == input_enable_hotkey ]] && continue
        if [[ -n "${ra_vu[$val]:-}" ]]; then ra_doublons+=$'\n'"      « $val » : ${ra_vu[$val]} + $cle"; fi
        ra_vu[$val]="${ra_vu[$val]:+${ra_vu[$val]} + }$cle"
    done < <(grep -E '^[[:space:]]*input_[a-z0-9_]+[[:space:]]*=' "$RA_CFG" \
             | grep -vE '_(btn|axis|mbtn)[[:space:]]*=|input_(driver|joypad_driver|keyboard_layout|autodetect|menu_toggle_gamepad|player[0-9]+_(joypad_index|analog_dpad_mode|device))' \
             | grep -E '^[[:space:]]*input_player1_|^[[:space:]]*input_(menu_toggle|exit_emulator|reset|save_state|load_state|state_slot_|toggle_fast_forward|hold_fast_forward|pause_toggle|screenshot|rewind|enable_hotkey)')
    if [[ -n "$ra_doublons" ]]; then
        echo "  ${J}Touches partagées${N} (normal pour un bouton + son raccourci avec hotkey) :$ra_doublons"
    fi
fi

echo
echo "  Surcharges par système (input_* dans configs/<système>/retroarch.cfg) :"
trouve=0
for f in "$CONFIGS"/*/retroarch.cfg; do
    [[ "$f" == "$RA_CFG" || ! -r "$f" ]] && continue
    lignes="$(grep -E '^[[:space:]]*input_' "$f" 2>/dev/null)"
    [[ -z "$lignes" ]] && continue
    trouve=1
    echo "    - ${f#"$CONFIGS"/}"
    sed 's/^/        /' <<<"$lignes"
    grep -qE '^[[:space:]]*input_(driver|player1_(up|down|left|right|a|b))[[:space:]]*=' <<<"$lignes" \
        && alerte "${f#"$CONFIGS"/} redéfinit des touches clavier ou le pilote : il passe devant la config globale pour ce système."
done
[[ "$trouve" -eq 0 ]] && echo "    aucune"

echo
echo "  Profils manettes (retroarch-joypads) :"
ls -1 "$CONFIGS/all/retroarch-joypads" 2>/dev/null | sed 's/^/    /' || echo "    aucun"

echo
if [[ -r "$AUTOCONF" ]]; then
    echo "  autoconf.cfg :"
    sed 's/^/    /' "$AUTOCONF"
    [[ "$(valeur_ini "$AUTOCONF" disable)" == "1" ]] \
        && alerte "autoconf.cfg contient disable = 1 : RetroPie ne recopie plus la config d'ES vers RetroArch (inputconfiguration.sh ne fait rien)."
else
    echo "  autoconf.cfg absent (normal : la recopie ES → RetroArch est active)"
fi

if [[ -r /dev/shm/runcommand.log ]]; then
    echo
    echo "  Dernier lancement de jeu (/dev/shm/runcommand.log, lignes liées aux entrées) :"
    grep -iE 'input|udev|keyboard|joypad|autoconf' /dev/shm/runcommand.log | tail -n 15 | sed 's/^/    /'
fi

# ---------------------------------------------------------------------------
titre "6. Ce qui saute aux yeux"
if [[ "${#ALERTES[@]}" -eq 0 ]]; then
    echo "  Rien d'anormal détecté automatiquement. Tester à la main : voir docs/clavier.md, « Tests »."
else
    for a in "${ALERTES[@]}"; do echo "  ${J}•${N} $a"; done
fi
echo
echo "Fin du diagnostic (aucun fichier modifié)."
