#!/usr/bin/env bash
# inventaire-config.sh — inventaire en LECTURE SEULE d'une installation RetroPie.
#
# Rapport texte (sur la sortie standard uniquement) :
#   - thème EmulationStation (es_settings.cfg, thèmes installés)
#   - manettes et clavier (es_input.cfg, retroarch.cfg, retroarch-joypads/, autoconfig, layout clavier)
#   - jeux, gamelists et médias par système
#
# Usage :
#   inventaire-config.sh [options] [RACINE]
#
#   RACINE      racine du système à inventorier (défaut : /).
#               - en SSH sur le Pi : laisser /  (ou ne rien mettre)
#               - carte SD montée sur un autre PC : point de montage de la partition ext4,
#                 de préférence montée en lecture seule :  mount -o ro,noload /dev/sdX2 /mnt/rpi
#
# Options :
#   -u UTILISATEUR   compte RetroPie (défaut : pi)
#   -b DOSSIER       partition boot à lire en plus (défaut : RACINE/boot si elle contient config.txt)
#   --rw-ok          accepter une RACINE (autre que /) montée en lecture-écriture
#   --sans-medias    ne pas compter les jeux et médias (plus rapide)
#   -h, --help       cette aide
#
# Exemple :  ./inventaire-config.sh /mnt/rpi > rapport.txt
#
# Garanties : le script n'écrit aucun fichier, ne monte rien, ne modifie rien.
# Les valeurs sensibles (mots de passe, jetons, identifiants) sont masquées.
# Compatible bash 4.4+ (Raspbian buster : bash 5.0).

set -u
set -o pipefail
export LC_ALL=C

PI_USER=pi
ROOT=/
BOOT=
RW_OK=0
MEDIAS=1

usage() { sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; }
die()   { echo "ERREUR : $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
    case "$1" in
        -u) [ $# -ge 2 ] || die "-u attend un nom d'utilisateur"; PI_USER=$2; shift 2 ;;
        -b) [ $# -ge 2 ] || die "-b attend un dossier"; BOOT=$2; shift 2 ;;
        --rw-ok) RW_OK=1; shift ;;
        --sans-medias) MEDIAS=0; shift ;;
        -h|--help) usage; exit 0 ;;
        -*) die "option inconnue : $1 (voir --help)" ;;
        *) ROOT=$1; shift ;;
    esac
done

# ---------------------------------------------------------------- garde-fous

[ -d "$ROOT" ] || die "RACINE introuvable : $ROOT"
ROOT=$(cd "$ROOT" && pwd -P) || die "RACINE illisible : $ROOT"

if [ "$ROOT" != "/" ]; then
    mountpoint -q "$ROOT" || die "$ROOT n'est pas un point de montage (carte absente ou non montée ?)"
    opts=$(findmnt -no OPTIONS --target "$ROOT" 2>/dev/null | head -n1)
    case ",$opts," in
        *,ro,*) : ;;
        *) [ "$RW_OK" -eq 1 ] || die "$ROOT est monté en lecture-écriture ($opts). Remonter en ro,noload, ou relancer avec --rw-ok." ;;
    esac
fi

R=${ROOT%/}                                   # préfixe des chemins ("" si /)
HOME_PI="$R/home/$PI_USER"
CFG="$R/opt/retropie/configs"
ALL="$CFG/all"
ES_ALL="$ALL/emulationstation"
ROMS="$HOME_PI/RetroPie/roms"

[ -d "$R/opt/retropie" ] || die "pas de /opt/retropie sous $ROOT : est-ce bien la partition système RetroPie ?"
[ -d "$HOME_PI" ] || echo "ATTENTION : $HOME_PI introuvable (utiliser -u ?)" >&2

if [ -z "$BOOT" ] && [ -f "$R/boot/config.txt" ]; then BOOT="$R/boot"; fi

# ---------------------------------------------------------------- outils d'affichage

titre()  { printf '\n==============================================================\n== %s\n==============================================================\n' "$*"; }
stitre() { printf '\n--- %s\n' "$*"; }
rel()    { local p=$1; [ -n "$R" ] && p=${p#"$R"}; printf '%s' "${p:-/}"; }

# Masque la valeur des clés sensibles : clé = "****"
masquer() {
    sed -E 's/^([[:space:]]*[A-Za-z0-9_.]*(pass|password|token|secret|apikey|api_key|username|user_name|nick|cheevos_user)[A-Za-z0-9_]*[[:space:]]*=[[:space:]]*).*/\1"****"/I'
}

# Lignes non vides et non commentées d'un fichier "clé = valeur"
actives() { grep -vE '^[[:space:]]*(#|$)' "$1" 2>/dev/null | masquer; }

# Chemin réel d'un chemin de la carte, liens suivis À L'INTÉRIEUR de la racine.
# Sur une carte montée sur un autre PC, un lien absolu (/opt/retropie/...) vise
# sinon le PC hôte : il paraîtrait cassé alors qu'il marche sur le Pi.
#   resoudre /home/pi/.config/retroarch/autoconfig  ->  $R/opt/retropie/configs/all/retroarch/autoconfig
resoudre() {
    local p=$1
    [ -z "$R" ] && { printf '%s' "$p"; return; }
    local reste=${p#/} cur="" comp cible n=0
    while [ -n "$reste" ]; do
        comp=${reste%%/*}
        if [ "$comp" = "$reste" ]; then reste=""; else reste=${reste#*/}; fi
        case $comp in
            ""|.) continue ;;
            ..)   cur=${cur%/*}; continue ;;
        esac
        if [ -L "$R$cur/$comp" ]; then
            n=$((n + 1)); [ "$n" -gt 40 ] && break       # boucle de liens
            cible=$(readlink "$R$cur/$comp")
            case $cible in /*) cur="" ;; esac
            reste=${cible#/}${reste:+/$reste}
        else
            cur="$cur/$comp"
        fi
    done
    printf '%s%s' "$R" "${cur:-/}"
}

# Décrit un chemin (fichier, lien, dossier, absent)
decrire() {
    local f=$1 g
    g=$(resoudre "$(rel "$f")")
    if [ -L "$f" ]; then
        printf '%s -> %s%s\n' "$(rel "$f")" "$(readlink "$f")" "$([ -e "$g" ] || echo '  (LIEN CASSÉ)')"
    elif [ -f "$g" ]; then
        printf '%s  (%s octets, modifié %s)%s\n' "$(rel "$f")" "$(stat -c %s "$g")" "$(stat -c %y "$g" | cut -d. -f1)" \
            "$([ "$g" != "$f" ] && printf '  = %s' "$(rel "$g")")"
    elif [ -d "$g" ]; then
        printf '%s/  (dossier, %s entrées)%s\n' "$(rel "$f")" "$(find "$g" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l)" \
            "$([ "$g" != "$f" ] && printf '  = %s' "$(rel "$g")")"
    else
        printf '%s  (absent)\n' "$(rel "$f")"
    fi
}

# Affiche un fichier entier, indenté, valeurs sensibles masquées
montrer() {
    local g
    decrire "$1"
    g=$(resoudre "$(rel "$1")")
    [ -f "$g" ] && sed 's/^/    /' "$g" | masquer
    return 0
}

# ---------------------------------------------------------------- en-tête

titre "Inventaire RetroPie (lecture seule)"
echo "Date du rapport : $(date '+%Y-%m-%d %H:%M %Z')"
echo "Racine          : $ROOT"
[ "$ROOT" != "/" ] && echo "Options montage : $(findmnt -no OPTIONS --target "$ROOT" 2>/dev/null | head -n1)"
echo "Utilisateur     : $PI_USER"
[ -f "$R/etc/os-release" ] && echo "Système         : $(. "$R/etc/os-release" 2>/dev/null; echo "${PRETTY_NAME:-?}")"
for v in "$R/opt/retropie/VERSION" "$HOME_PI/RetroPie-Setup/.version"; do
    [ -f "$v" ] && echo "RetroPie        : $(head -n1 "$v") ($(rel "$v"))"
done
if [ "$ROOT" = "/" ] && [ -r /proc/device-tree/model ]; then
    echo "Machine         : $(tr -d '\0' < /proc/device-tree/model)"
fi

# ---------------------------------------------------------------- thème ES

titre "1. EmulationStation : réglages et thème"

stitre "es_settings.cfg"
for f in "$ES_ALL/es_settings.cfg" "$HOME_PI/.emulationstation/es_settings.cfg"; do
    montrer "$f"
done

ES_SETTINGS="$ES_ALL/es_settings.cfg"
[ -f "$ES_SETTINGS" ] || ES_SETTINGS="$HOME_PI/.emulationstation/es_settings.cfg"
THEME=$(sed -n 's/.*name="ThemeSet" value="\([^"]*\)".*/\1/p' "$ES_SETTINGS" 2>/dev/null | head -n1)
stitre "Thème actif (ThemeSet) : ${THEME:-non défini → thème par défaut}"

stitre "Thèmes installés"
for d in "$R/etc/emulationstation/themes" "$ES_ALL/themes" "$HOME_PI/.emulationstation/themes"; do
    decrire "$d"
    if [ -d "$d" ]; then
        for t in "$d"/*/; do
            [ -d "$t" ] || continue
            n=$(basename "$t")
            nsys=$(find "$t" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)
            printf '    %-30s %4s sous-dossiers  %s%s\n' "$n" "$nsys" "$(du -sh "$t" 2>/dev/null | cut -f1)" \
                "$([ "$n" = "$THEME" ] && echo '   <== ACTIF')"
        done
    fi
done

stitre "es_systems.cfg (systèmes déclarés)"
for f in "$R/etc/emulationstation/es_systems.cfg" "$ES_ALL/es_systems.cfg" "$HOME_PI/.emulationstation/es_systems.cfg"; do
    decrire "$f"
    [ -f "$f" ] && printf '    %s systèmes : %s\n' "$(grep -c '<system>' "$f")" \
        "$(sed -n 's:.*<name>\(.*\)</name>.*:\1:p' "$f" | tr '\n' ' ')"
done

# ---------------------------------------------------------------- manettes / clavier ES

titre "2. Manettes et clavier dans EmulationStation (es_input.cfg)"

ES_INPUT="$ES_ALL/es_input.cfg"
[ -f "$ES_INPUT" ] || ES_INPUT="$HOME_PI/.emulationstation/es_input.cfg"
decrire "$ES_INPUT"
decrire "$HOME_PI/.emulationstation/es_input.cfg"
if [ -f "$ES_INPUT" ]; then
    n=$(grep -c '<inputConfig' "$ES_INPUT")
    echo "Périphériques configurés : $n"
    grep -q 'type="keyboard"' "$ES_INPUT" && echo "Clavier configuré : OUI" || echo "Clavier configuré : NON  <== piste pour la navigation au clavier"
    # Une ligne de résumé par périphérique, puis ses entrées
    awk '
        /<inputConfig/ {
            t=$0; d=$0; g=$0
            sub(/.*type="/,"",t); sub(/".*/,"",t)
            sub(/.*deviceName="/,"",d); sub(/".*/,"",d)
            if (g ~ /deviceGUID="/) { sub(/.*deviceGUID="/,"",g); sub(/".*/,"",g) } else g="-"
            printf "\n  [%s] %s  (GUID %s)\n", t, d, g; next
        }
        /<input / {
            n=$0; ty=$0; id=$0; v=$0
            sub(/.*name="/,"",n); sub(/".*/,"",n)
            sub(/.*type="/,"",ty); sub(/".*/,"",ty)
            sub(/.*id="/,"",id); sub(/".*/,"",id)
            sub(/.*value="/,"",v); sub(/".*/,"",v)
            printf "      %-14s %-7s id=%-6s value=%s\n", n, ty, id, v
        }
    ' "$ES_INPUT"
fi

stitre "Scripts de configuration des entrées (RetroPie)"
decrire "$R/opt/retropie/supplementary/emulationstation/scripts/inputconfiguration.sh"
decrire "$R/opt/retropie/supplementary/emulationstation/scripts/configscripts"
if [ -d "$R/opt/retropie/supplementary/emulationstation/scripts/configscripts" ]; then
    ls -1 "$R/opt/retropie/supplementary/emulationstation/scripts/configscripts" | sed 's/^/    /'
fi

# ---------------------------------------------------------------- RetroArch

titre "3. RetroArch : configuration globale"

RA_CFG="$ALL/retroarch.cfg"
decrire "$RA_CFG"
if [ -f "$RA_CFG" ]; then
    stitre "Pilotes et réglages clés"
    actives "$RA_CFG" | grep -E '^[[:space:]]*(input_driver|input_joypad_driver|input_autodetect_enable|joypad_autoconfig_dir|input_keyboard_layout|input_menu_toggle_gamepad_combo|input_enable_hotkey|input_hotkey_block_delay|menu_driver|video_driver|audio_driver|config_save_on_exit|input_remapping_directory|input_max_users|all_users_control_menu|menu_unified_controls|input_auto_game_focus|keyboard_gamepad_enable|keyboard_gamepad_mapping_type|menu_screensaver_timeout)[[:space:]]*=' | sed 's/^/    /'
    stitre "Toutes les touches et boutons actifs (input_*)"
    actives "$RA_CFG" | grep -E '^[[:space:]]*input_' | sed 's/^/    /'
    stitre "Nombre de lignes actives : $(actives "$RA_CFG" | wc -l)"
fi
stitre "Copie de référence et sauvegardes"
for f in "$ALL"/retroarch.cfg*; do
    [ "$f" = "$RA_CFG" ] && continue
    [ -e "$f" ] && decrire "$f"
done

titre "4. RetroArch : manettes (retroarch-joypads et autoconfig)"

DEJA_LUS=" "
for d0 in "$ALL/retroarch-joypads" "$ALL/retroarch/autoconfig" "$HOME_PI/.config/retroarch/autoconfig"; do
    stitre "$(rel "$d0")"
    decrire "$d0"
    d=$(resoudre "$(rel "$d0")")
    [ -d "$d" ] || continue
    case "$DEJA_LUS" in
        *" $d "*) echo "    (même dossier que $(rel "$d"), déjà listé)"; continue ;;
    esac
    DEJA_LUS="$DEJA_LUS$d "
    while IFS= read -r f; do
        dev=$(sed -n 's/^[[:space:]]*input_device[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p' "$f" | head -n1)
        drv=$(sed -n 's/^[[:space:]]*input_driver[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p' "$f" | head -n1)
        vid=$(sed -n 's/^[[:space:]]*input_vendor_id[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p' "$f" | head -n1)
        pid=$(sed -n 's/^[[:space:]]*input_product_id[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p' "$f" | head -n1)
        nb=$(grep -cE '^[[:space:]]*input_.*_(btn|axis)[[:space:]]*=' "$f")
        printf '    %-45s device="%s" driver=%s vid=%s pid=%s  (%s boutons/axes)\n' \
            "${f#"$d"/}" "${dev:-?}" "${drv:-?}" "${vid:--}" "${pid:--}" "$nb"
    done < <(find "$d" -type f -name '*.cfg' 2>/dev/null | sort)
done

titre "5. RetroArch : surcharges par système"

for d in "$CFG"/*/; do
    s=$(basename "$d")
    [ "$s" = "all" ] && continue
    f="$d/retroarch.cfg"
    [ -f "$f" ] || continue
    lignes=$(actives "$f")
    # On ignore la seule ligne standard #include ; on signale le reste
    autres=$(printf '%s\n' "$lignes" | grep -vE '^[[:space:]]*#include' | grep -v '^$')
    if [ -n "$autres" ]; then
        printf '\n  %s :\n' "$s"
        printf '%s\n' "$autres" | sed 's/^/      /'
    fi
done
stitre "Remaps et overrides (fichiers .rmp / .cfg sous config/)"
for d in "$ALL/retroarch/config" "$CFG"/*/remaps "$ALL/retroarch/remaps"; do
    [ -d "$d" ] || continue
    printf '    %s : %s fichiers\n' "$(rel "$d")" "$(find "$d" -type f 2>/dev/null | wc -l)"
    find "$d" -type f 2>/dev/null | sort | sed "s|^$d/|        |"
done

titre "6. RetroPie : émulateurs par défaut et lancement"

stitre "Émulateur par défaut par système (emulators.cfg)"
for f in "$CFG"/*/emulators.cfg; do
    [ -f "$f" ] || continue
    s=$(basename "$(dirname "$f")")
    def=$(sed -n 's/^[[:space:]]*default[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}.*/\1/p' "$f" | head -n1)
    printf '    %-16s %s\n' "$s" "${def:-?}"
done
stitre "Choix par jeu (emulators.cfg global)"
f="$ALL/emulators.cfg"; decrire "$f"; [ -f "$f" ] && actives "$f" | sed 's/^/    /'
stitre "runcommand.cfg"
f="$ALL/runcommand.cfg"; decrire "$f"; [ -f "$f" ] && actives "$f" | sed 's/^/    /'
stitre "autostart.sh"
montrer "$ALL/autostart.sh"

titre "7. Clavier système et règles udev"

stitre "Layout clavier (/etc/default/keyboard)"
f="$R/etc/default/keyboard"; decrire "$f"; [ -f "$f" ] && actives "$f" | sed 's/^/    /'
stitre "Console (/etc/default/console-setup)"
f="$R/etc/default/console-setup"; decrire "$f"; [ -f "$f" ] && actives "$f" | sed 's/^/    /'
stitre "Règles udev personnalisées"
for f in "$R"/etc/udev/rules.d/*; do
    [ -e "$f" ] || continue
    decrire "$f"
done
stitre "Pilotes manette (modprobe.d)"
for f in "$R"/etc/modprobe.d/*; do
    [ -f "$f" ] || continue
    grep -qiE 'joy|xpad|hid|8bitdo|ps3|ps4|bluetooth|btusb' "$f" && { decrire "$f"; actives "$f" | sed 's/^/    /'; }
done
stitre "Manettes Bluetooth appairées"
if [ -d "$R/var/lib/bluetooth" ]; then
    # Liste seulement les noms des appareils, pas les clés d'appairage
    n=0
    while IFS= read -r info; do
        nom=$(sed -n 's/^Name=//p' "$info" 2>/dev/null | head -n1)
        printf '    %s\n' "${nom:-?}"; n=$((n+1))
    done < <(find "$R/var/lib/bluetooth" -mindepth 3 -maxdepth 3 -name info 2>/dev/null)
    [ "$n" -eq 0 ] && echo "    aucune (ou dossier illisible sans root)"
else
    echo "    /var/lib/bluetooth absent"
fi

if [ "$ROOT" = "/" ]; then
    stitre "Périphériques d'entrée branchés maintenant (live)"
    if [ -r /proc/bus/input/devices ]; then
        sed -n 's/^N: Name="\(.*\)"/    \1/p' /proc/bus/input/devices
    fi
    command -v lsusb >/dev/null 2>&1 && { stitre "lsusb"; lsusb | sed 's/^/    /'; }
fi

# ---------------------------------------------------------------- boot

if [ -n "$BOOT" ]; then
    titre "8. Partition boot : config.txt (lignes actives)"
    f="$BOOT/config.txt"; decrire "$f"; [ -f "$f" ] && actives "$f" | sed 's/^/    /'
fi

# ---------------------------------------------------------------- jeux et médias

if [ "$MEDIAS" -eq 1 ]; then
    titre "9. Jeux, gamelists et médias par système"

    MEDIA_DIR="$ES_ALL/downloaded_media"
    GL_DIRS=("$ES_ALL/gamelists" "$HOME_PI/.emulationstation/gamelists")

    printf '\n%-16s %6s %9s %6s %7s %7s %7s %7s  %s\n' \
        "Système" "Jeux" "Taille" "GList" "Screens" "Marquee" "Vidéos" "Autres" "Extensions"
    printf '%s\n' "------------------------------------------------------------------------------------------------"

    if [ -d "$ROMS" ]; then
        for d in "$ROMS"/*; do
            [ -e "$d" ] || continue
            s=$(basename "$d")
            if [ -L "$d" ]; then
                printf '%-16s -> %s\n' "$s" "$(readlink "$d")"
                continue
            fi
            [ -d "$d" ] || continue
            # Jeux : fichiers hors métadonnées ; un .cue/.m3u/.gdi compte pour ses pistes
            jeux=$(find "$d" -type f ! -name 'gamelist.xml' ! -name '*.txt' ! -name '*.srm' ! -name '*.state*' \
                        ! -name '*.auto' ! -name '.*' ! -path '*/media/*' 2>/dev/null \
                   | awk '
                        { f=$0; e=tolower(f); sub(/.*\./,"",e); n++
                          if (e=="bin" || e=="raw") bins++
                          if (e=="cue" || e=="m3u" || e=="gdi" || e=="ccd") idx++
                          ext[e]++ }
                        END { if (idx>0) n-=bins; printf "%d\t", n
                              for (k in ext) printf "%s:%d ", k, ext[k] }')
            nb=${jeux%%$'\t'*}; exts=${jeux#*$'\t'}
            taille=$(du -sh "$d" 2>/dev/null | cut -f1)
            gl=0
            for g in "${GL_DIRS[@]/%//$s/gamelist.xml}" "$d/gamelist.xml"; do
                [ -f "$g" ] && { gl=$(grep -o '<game[ >]' "$g" | wc -l); break; }
            done
            sc=0; mq=0; vi=0; au=0
            if [ -d "$MEDIA_DIR/$s" ]; then
                sc=$(find "$MEDIA_DIR/$s/screenshots" -type f 2>/dev/null | wc -l)
                mq=$(find "$MEDIA_DIR/$s/marquees" -type f 2>/dev/null | wc -l)
                vi=$(find "$MEDIA_DIR/$s/videos" -type f 2>/dev/null | wc -l)
                au=$(find "$MEDIA_DIR/$s" -type f ! -path '*/screenshots/*' ! -path '*/marquees/*' ! -path '*/videos/*' 2>/dev/null | wc -l)
            fi
            # Médias rangés à côté des ROMs (downloaded_images, media/...)
            loc=$(find "$d" -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.mp4' \) 2>/dev/null | wc -l)
            [ "$loc" -gt 0 ] && au=$((au+loc))
            [ "$nb" -eq 0 ] && [ "$gl" -eq 0 ] && [ "$sc$mq$vi$au" = "0000" ] && continue
            printf '%-16s %6s %9s %6s %7s %7s %7s %7s  %s\n' "$s" "$nb" "$taille" "$gl" "$sc" "$mq" "$vi" "$au" "$exts"
        done
        echo
        echo "(Jeux = fichiers ROM, pistes .bin/.raw non comptées quand un .cue/.m3u/.gdi est présent ;"
        echo " Autres = médias hors screenshots/marquees/videos, dont les images rangées avec les ROMs.)"
    else
        echo "Dossier ROMs absent : $(rel "$ROMS")"
    fi

    stitre "Systèmes vides (dossier ROM sans jeu)"
    if [ -d "$ROMS" ]; then
        vides=""
        for d in "$ROMS"/*/; do
            [ -L "${d%/}" ] && continue
            [ -z "$(find "$d" -type f ! -name '.*' ! -name '*.txt' 2>/dev/null | head -n1)" ] && vides="$vides $(basename "$d")"
        done
        echo "   ${vides:- aucun}"
    fi

    stitre "Médias sans dossier ROM correspondant"
    if [ -d "$MEDIA_DIR" ]; then
        orph=""
        for m in "$MEDIA_DIR"/*/; do
            s=$(basename "$m"); [ -e "$ROMS/$s" ] || orph="$orph $s"
        done
        echo "   ${orph:- aucun}"
    fi

    stitre "Totaux"
    printf '    ROMs           : %s\n' "$(du -sh "$ROMS" 2>/dev/null | cut -f1)"
    printf '    downloaded_media: %s fichiers, %s\n' "$(find "$MEDIA_DIR" -type f 2>/dev/null | wc -l)" "$(du -sh "$MEDIA_DIR" 2>/dev/null | cut -f1)"
    printf '    Vidéos (toute la racine home+configs) : %s\n' \
        "$(find "$HOME_PI" "$ALL" -type f \( -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.avi' \) 2>/dev/null | wc -l)"
    printf '    BIOS           : %s fichiers dans %s\n' "$(find "$HOME_PI/RetroPie/BIOS" -type f 2>/dev/null | wc -l)" "$(rel "$HOME_PI/RetroPie/BIOS")"
fi

titre "Fin du rapport"
exit 0
