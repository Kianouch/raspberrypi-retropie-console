#!/usr/bin/env bash
# lib-touches.sh — table des codes de touches SDL2 utilisés par EmulationStation
# (es_input.cfg) et des noms de touches de RetroArch (retroarch.cfg).
# Table reprise de RetroPie-Setup :
#   scriptmodules/supplementary/emulationstation/configscripts/retroarch.sh
# À sourcer, pas à exécuter.

declare -gA NOM_DE_SDL=(
    [1073741904]=left
    [1073741903]=right
    [1073741906]=up
    [1073741905]=down
    [13]=enter
    [1073741912]=kp_enter
    [9]=tab
    [1073741897]=insert
    [127]=del
    [1073741901]=end
    [1073741898]=home
    [1073742053]=rshift
    [1073742049]=shift
    [1073742048]=ctrl
    [1073742050]=alt
    [32]=space
    [27]=escape
    [43]=add
    [45]=minus
    [1073741911]=kp_plus
    [1073741910]=kp_minus
    [1073741882]=f1
    [1073741883]=f2
    [1073741884]=f3
    [1073741885]=f4
    [1073741886]=f5
    [1073741887]=f6
    [1073741888]=f7
    [1073741889]=f8
    [1073741890]=f9
    [1073741891]=f10
    [1073741892]=f11
    [1073741893]=f12
    [48]=num0
    [49]=num1
    [50]=num2
    [51]=num3
    [52]=num4
    [53]=num5
    [54]=num6
    [55]=num7
    [56]=num8
    [57]=num9
    [1073741899]=pageup
    [1073741902]=pagedown
    [1073741922]=keypad0
    [1073741913]=keypad1
    [1073741914]=keypad2
    [1073741915]=keypad3
    [1073741916]=keypad4
    [1073741917]=keypad5
    [1073741918]=keypad6
    [1073741919]=keypad7
    [1073741920]=keypad8
    [1073741921]=keypad9
    [46]=period
    [1073741881]=capslock
    [1073741907]=numlock
    [8]=backspace
    [42]=multiply
    [47]=slash
    [1073741894]=print_screen
    [1073741895]=scroll_lock
    [96]=backquote
    [1073741896]=pause
    [39]=quote
    [44]=comma
    [59]=semicolon
    [61]=equals
    [91]=leftbracket
    [92]=backslash
    [93]=rightbracket
    [1073741923]=kp_period
    [1073741927]=kp_equals
    [1073742052]=rctrl
    [1073742054]=ralt
    [97]=a
    [98]=b
    [99]=c
    [100]=d
    [101]=e
    [102]=f
    [103]=g
    [104]=h
    [105]=i
    [106]=j
    [107]=k
    [108]=l
    [109]=m
    [110]=n
    [111]=o
    [112]=p
    [113]=q
    [114]=r
    [115]=s
    [116]=t
    [117]=u
    [118]=v
    [119]=w
    [120]=x
    [121]=y
    [122]=z
    [0]=nul
)

declare -gA SDL_DE_NOM=()
for _code in "${!NOM_DE_SDL[@]}"; do
    SDL_DE_NOM[${NOM_DE_SDL[$_code]}]=$_code
done
unset _code
# Dans la table d'origine, 45 et 47 apparaissent deux fois (subtract/minus,
# divide/slash) et c'est la dernière valeur qui gagne : minus et slash.

# nom_touche CODE  -> affiche le nom RetroArch d'un code SDL (ou « code:N »)
nom_touche() {
    local c="$1"
    if [[ -n "${NOM_DE_SDL[$c]:-}" ]]; then
        echo "${NOM_DE_SDL[$c]}"
    else
        echo "code:$c"
    fi
}

# Entrées EmulationStation reconnues dans un profil.
ENTREES_ES="up down left right a b x y start select leftshoulder rightshoulder lefttrigger righttrigger leftthumb rightthumb hotkeyenable pageup pagedown"

# lire_profil FICHIER
# Remplit le tableau associatif global PROFIL[entrée]=code_SDL.
# Renvoie 1 (avec un message sur stderr) si le profil est invalide :
# entrée inconnue, touche inconnue, entrée en double ou touche utilisée deux fois.
lire_profil() {
    local fichier="$1" ligne entree touche n=0 erreurs=0
    declare -gA PROFIL=()
    declare -A deja=()
    [[ -r "$fichier" ]] || { echo "profil illisible : $fichier" >&2; return 1; }
    while IFS= read -r ligne || [[ -n "$ligne" ]]; do
        n=$((n + 1))
        ligne="${ligne%%#*}"
        [[ "$ligne" =~ ^[[:space:]]*$ ]] && continue
        if [[ ! "$ligne" =~ ^[[:space:]]*([a-z]+)[[:space:]]*=[[:space:]]*([a-z0-9_]+)[[:space:]]*$ ]]; then
            echo "ligne $n : format attendu « bouton = touche »" >&2; erreurs=1; continue
        fi
        entree="${BASH_REMATCH[1]}"; touche="${BASH_REMATCH[2]}"
        if [[ " $ENTREES_ES " != *" $entree "* ]]; then
            echo "ligne $n : bouton inconnu « $entree »" >&2; erreurs=1; continue
        fi
        if [[ -z "${SDL_DE_NOM[$touche]:-}" ]]; then
            echo "ligne $n : touche inconnue « $touche »" >&2; erreurs=1; continue
        fi
        if [[ -n "${PROFIL[$entree]:-}" ]]; then
            echo "ligne $n : « $entree » est défini deux fois" >&2; erreurs=1; continue
        fi
        if [[ -n "${deja[$touche]:-}" ]]; then
            echo "ligne $n : la touche « $touche » sert déjà pour « ${deja[$touche]} »" >&2; erreurs=1; continue
        fi
        PROFIL[$entree]="${SDL_DE_NOM[$touche]}"
        deja[$touche]="$entree"
    done < "$fichier"
    local requis
    for requis in up down left right a b start select; do
        [[ -n "${PROFIL[$requis]:-}" ]] || { echo "bouton obligatoire absent : $requis" >&2; erreurs=1; }
    done
    return "$erreurs"
}
