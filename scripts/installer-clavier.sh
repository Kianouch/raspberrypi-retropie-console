#!/usr/bin/env bash
# installer-clavier.sh — installe une config clavier pour EmulationStation et
# RetroArch, avec sauvegarde préalable.
#
# Par défaut, SIMULATION : rien n'est écrit, le script montre ce qu'il ferait.
#
# Usage, en SSH sur le Pi, en tant qu'utilisateur pi (pas sudo) :
#   bash scripts/installer-clavier.sh                      # simulation
#   bash scripts/installer-clavier.sh --appliquer          # installe
#   bash scripts/installer-clavier.sh --appliquer mon.conf # autre profil
#
# Ce que fait --appliquer :
#   1. sauvegarde es_input.cfg, es_temporaryinput.cfg, retroarch.cfg et
#      autoconf.cfg dans ~/sauvegardes-clavier/<date>/ ;
#   2. remplace le bloc clavier d'es_input.cfg (les manettes sont gardées) ;
#   3. appelle inputconfiguration.sh de RetroPie, exactement comme le fait ES
#      après une configuration au clavier : il écrit les touches dans
#      configs/all/retroarch.cfg ;
#   4. remet input_driver = "udev" dans retroarch.cfg s'il vaut autre chose
#      (« x » par exemple, après un « Enregistrer la configuration » de
#      RetroArch) : sans bureau X, seul udev lit le clavier ;
#   5. affiche les différences. Pour revenir en arrière :
#      bash scripts/restaurer-clavier.sh ~/sauvegardes-clavier/<date>

set -euo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-touches.sh
source "$ICI/lib-touches.sh"

RETROPIE="${RETROPIE_ROOT:-/opt/retropie}"
CONFIGS="$RETROPIE/configs"
ES_DIR="${ES_DIR:-$HOME/.emulationstation}"
ES_INPUT="$ES_DIR/es_input.cfg"
ES_TEMP="$ES_DIR/es_temporaryinput.cfg"
RA_CFG="$CONFIGS/all/retroarch.cfg"
AUTOCONF="$CONFIGS/all/autoconf.cfg"
INPUTCONF="${INPUTCONF:-$RETROPIE/supplementary/emulationstation/scripts/inputconfiguration.sh}"
SAUVEGARDES="${SAUVEGARDES:-$HOME/sauvegardes-clavier}"

appliquer=0
profil="$ICI/../config/clavier-reference.conf"
for arg in "$@"; do
    case "$arg" in
        --appliquer) appliquer=1 ;;
        -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        -*) echo "option inconnue : $arg" >&2; exit 2 ;;
        *) profil="$arg" ;;
    esac
done

stop() { echo "ARRÊT : $*" >&2; exit 1; }

# --- Garde-fous -------------------------------------------------------------
[[ "$(id -u)" -ne 0 ]] || stop "ne pas lancer en root/sudo : la config est celle de l'utilisateur pi."
[[ -d "$CONFIGS/all" ]] || stop "$CONFIGS/all introuvable : ce n'est pas une installation RetroPie."
[[ -x "$INPUTCONF" ]] || stop "$INPUTCONF introuvable."
command -v python3 >/dev/null || stop "python3 est nécessaire."
command -v xmlstarlet >/dev/null || stop "xmlstarlet est nécessaire (installé normalement avec RetroPie)."
[[ -d "$ES_DIR" ]] || stop "$ES_DIR introuvable."

lire_profil "$profil" || stop "profil invalide : $profil"

# Pilote d'entrée de RetroArch : sous RetroPie (pas de bureau X), « udev ».
# Ligne absente = valeur par défaut de RetroPie, on n'y touche pas.
pilote_ra="$(sed -n 's/^[[:space:]]*input_driver[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p' "$RA_CFG" 2>/dev/null | tail -n 1)"
corriger_pilote=0
[[ -n "$pilote_ra" && "$pilote_ra" != "udev" ]] && corriger_pilote=1

if [[ "$(sed -n 's/^[[:space:]]*disable[[:space:]]*=[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}/\1/p' "$AUTOCONF" 2>/dev/null | tail -n 1)" == "1" ]]; then
    stop "$AUTOCONF contient disable = 1 : inputconfiguration.sh ne ferait rien côté RetroArch. Le remettre à 0 d'abord (voir docs/clavier.md)."
fi

if [[ "$appliquer" -eq 1 ]] && pgrep -f '/emulationstation/emulationstation( |$)' >/dev/null 2>&1; then
    stop "EmulationStation tourne : il réécrirait es_input.cfg en quittant. Quitter ES (menu Start > Quit > Quit EmulationStation) puis relancer ce script."
fi

# --- Bloc clavier à installer ------------------------------------------------
bloc_xml() {
    local e
    echo '  <inputConfig type="keyboard" deviceName="Keyboard" deviceGUID="-1">'
    for e in $ENTREES_ES; do
        [[ -n "${PROFIL[$e]:-}" ]] || continue
        printf '    <input name="%s" type="key" id="%s" value="1" />\n' "$e" "${PROFIL[$e]}"
    done
    echo '  </inputConfig>'
}

echo "Profil : $profil"
echo
printf '  %-14s %s\n' "bouton ES" "touche"
for e in $ENTREES_ES; do
    [[ -n "${PROFIL[$e]:-}" ]] && printf '  %-14s %s\n' "$e" "$(nom_touche "${PROFIL[$e]}")"
done
echo

if [[ "$appliquer" -eq 0 ]]; then
    echo "SIMULATION — bloc qui remplacerait le clavier dans $ES_INPUT :"
    echo
    bloc_xml
    echo
    echo "Puis : $INPUTCONF (met à jour $RA_CFG)."
    if [[ "$corriger_pilote" -eq 1 ]]; then
        echo "Puis : input_driver = \"$pilote_ra\" -> \"udev\" dans $RA_CFG (le clavier n'est pas lu sans udev)."
    else
        echo "input_driver : ${pilote_ra:-non défini (défaut RetroPie)}, rien à changer."
    fi
    echo "Pour le faire vraiment : bash $0 --appliquer${1:+ ...}"
    exit 0
fi

# --- 1. Sauvegarde ------------------------------------------------------------
horodatage="$(date +%Y-%m-%d_%H%M%S)"
dossier="$SAUVEGARDES/$horodatage"
mkdir -p "$dossier"
: > "$dossier/MANIFEST"
for f in "$ES_INPUT" "$ES_TEMP" "$RA_CFG" "$AUTOCONF"; do
    reel="$(readlink -f "$f" 2>/dev/null || echo "$f")"
    if [[ -e "$reel" ]]; then
        nom="$(echo "${reel#/}" | tr '/' '_')"
        cp -p "$reel" "$dossier/$nom" || stop "copie de $reel impossible"
        cmp -s "$reel" "$dossier/$nom" || stop "copie de $reel incomplète"
        printf 'copie\t%s\t%s\n' "$nom" "$reel" >> "$dossier/MANIFEST"
    else
        printf 'absent\t-\t%s\n' "$reel" >> "$dossier/MANIFEST"
    fi
done
echo "Sauvegarde : $dossier"

# --- 2. es_input.cfg -----------------------------------------------------------
cible_es="$(readlink -f "$ES_INPUT" 2>/dev/null || echo "$ES_INPUT")"
nouveau="$(mktemp "$(dirname "$cible_es")/.es_input.XXXXXX")"
bloc_xml | python3 -I -c '
import sys, xml.etree.ElementTree as ET
chemin, sortie = sys.argv[1], sys.argv[2]
bloc = ET.fromstring(sys.stdin.read())
try:
    arbre = ET.parse(chemin)
    racine = arbre.getroot()
except FileNotFoundError:
    racine = ET.Element("inputList")
    act = ET.SubElement(racine, "inputAction", type="onfinish")
    ET.SubElement(act, "command").text = sys.argv[3]
    arbre = ET.ElementTree(racine)
for c in racine.findall("inputConfig"):
    if c.get("type") == "keyboard":
        racine.remove(c)
racine.append(bloc)
if hasattr(ET, "indent"):
    ET.indent(arbre, "  ")
arbre.write(sortie, encoding="utf-8", xml_declaration=True)
' "$cible_es" "$nouveau" "$INPUTCONF" || { rm -f "$nouveau"; stop "écriture du nouvel es_input.cfg impossible (fichier d'origine intact)."; }
python3 -I -c 'import sys, xml.etree.ElementTree as ET; ET.parse(sys.argv[1])' "$nouveau" \
    || { rm -f "$nouveau"; stop "nouvel es_input.cfg invalide (fichier d'origine intact)."; }
[[ -e "$cible_es" ]] && chmod --reference="$cible_es" "$nouveau"
mv "$nouveau" "$cible_es"
echo "es_input.cfg : bloc clavier remplacé."

# --- 3. RetroArch via inputconfiguration.sh -----------------------------------
{ echo '<?xml version="1.0"?>'; echo '<inputList>'; bloc_xml; echo '</inputList>'; } > "$ES_TEMP"
"$INPUTCONF"
echo "retroarch.cfg : touches clavier mises à jour par inputconfiguration.sh."

# On remet es_temporaryinput.cfg dans son état d'avant.
temp_sauve="$(awk -F'\t' -v f="$(readlink -f "$ES_TEMP")" '$3 == f && $1 == "copie" {print $2}' "$dossier/MANIFEST")"
if [[ -n "$temp_sauve" ]]; then
    cp -p "$dossier/$temp_sauve" "$ES_TEMP"
else
    rm -f "$ES_TEMP"
fi

# --- 4. Pilote d'entrée de RetroArch -----------------------------------------
if [[ "$corriger_pilote" -eq 1 ]]; then
    reel_ra="$(readlink -f "$RA_CFG")"
    sed -i 's/^\([[:space:]]*input_driver[[:space:]]*=[[:space:]]*\).*$/\1"udev"/' "$reel_ra"
    grep -q '^[[:space:]]*input_driver[[:space:]]*=[[:space:]]*"udev"' "$reel_ra" \
        || stop "input_driver non corrigé dans $reel_ra (sauvegarde : $dossier)."
    echo "retroarch.cfg : input_driver « $pilote_ra » -> « udev »."
fi

# --- 5. Différences -----------------------------------------------------------
echo
echo "Changements dans retroarch.cfg :"
ra_sauve="$(awk -F'\t' -v f="$(readlink -f "$RA_CFG")" '$3 == f && $1 == "copie" {print $2}' "$dossier/MANIFEST")"
if [[ -n "$ra_sauve" ]]; then
    { diff -u "$dossier/$ra_sauve" "$RA_CFG" || true; } | grep "^[-+][^-+]" || echo "  (aucun)"
fi
echo
echo "Fait. Relancer EmulationStation (ou redémarrer : sudo reboot) puis suivre"
echo "les tests de docs/clavier.md. Retour arrière :"
echo "  bash $ICI/restaurer-clavier.sh $dossier"
