#!/usr/bin/env python3
"""generer-manettes.py — fabrique les profils de manettes du dépôt.

Outil de développement : il n'est PAS lancé sur le Pi. Il lit une sélection de
profils udev du projet libretro « retroarch-joypad-autoconfig » (licence MIT),
plus quelques profils écrits ici, et produit :

  config/manettes/retroarch/<nom>.cfg      profils RetroArch (autoconfig udev)
  config/manettes/es_input-manettes.xml    blocs <inputConfig> pour EmulationStation

Chaque profil RetroArch reçoit les raccourcis que RetroPie ajoute lui-même quand
on configure une manette dans EmulationStation (Select = hotkey, Select+Start
pour quitter, Select+X pour le menu…), pour que tout se comporte comme une
manette configurée à la main.

Usage :
  git clone https://github.com/libretro/retroarch-joypad-autoconfig /tmp/rjac
  git -C /tmp/rjac checkout e1efd36239320dd41c4d6834df2479411bea1f66
  python3 scripts/generer-manettes.py /tmp/rjac/udev
"""

import os
import re
import sys
import xml.etree.ElementTree as ET

ICI = os.path.dirname(os.path.abspath(__file__))
SORTIE = os.path.join(ICI, "..", "config", "manettes")

# Commit des profils libretro utilisés (pour retrouver la source exacte).
LIBRETRO_COMMIT = "e1efd36239320dd41c4d6834df2479411bea1f66"

# ---------------------------------------------------------------------------
# Sélection. Chaque entrée : (famille, fichier libretro ou None, surcharges).
# Les surcharges remplacent ou complètent les clés du fichier source ; avec
# fichier None, le profil est entièrement décrit ici.
# « input_device » est le nom exact donné par le noyau (evdev) : c'est aussi le
# nom que voit EmulationStation (SDL 2.0.10 de RetroPie sous buster le reprend
# tel quel). Un fichier libretro qui liste plusieurs noms (input_device_altN)
# est découpé en un profil par nom, car RetroArch 1.10 ne lit pas ces alias.
# ---------------------------------------------------------------------------

# Disposition DInput « SNES USB » la plus courante (puce DragonRise 0079:0011) :
# X=0 A=1 B=2 Y=3 L=4 R=5 Select=8 Start=9, croix sur les axes 0/1.
SNES_DINPUT = {
    "input_x_btn": "0", "input_a_btn": "1", "input_b_btn": "2", "input_y_btn": "3",
    "input_l_btn": "4", "input_r_btn": "5",
    "input_select_btn": "8", "input_start_btn": "9",
    "input_left_axis": "-0", "input_right_axis": "+0",
    "input_up_axis": "-1", "input_down_axis": "+1",
}

# Manette Switch en mode HID simple (Bluetooth sans le pilote hid-nintendo,
# absent du noyau 5.10 de Raspbian buster). D'après SDL_GameControllerDB.
SWITCH_HID_SIMPLE = {
    "input_b_btn": "0", "input_a_btn": "1", "input_y_btn": "2", "input_x_btn": "3",
    "input_l_btn": "4", "input_r_btn": "5", "input_l2_btn": "6", "input_r2_btn": "7",
    "input_select_btn": "8", "input_start_btn": "9",
    "input_l3_btn": "10", "input_r3_btn": "11",
    "input_up_btn": "h0up", "input_down_btn": "h0down",
    "input_left_btn": "h0left", "input_right_btn": "h0right",
    "input_l_x_plus_axis": "+0", "input_l_x_minus_axis": "-0",
    "input_l_y_plus_axis": "+1", "input_l_y_minus_axis": "-1",
    "input_r_x_plus_axis": "+2", "input_r_x_minus_axis": "-2",
    "input_r_y_plus_axis": "+3", "input_r_y_minus_axis": "-3",
}

# DualSense (PS5) avec hid-generic : le noyau 5.10 n'a pas hid-playstation.
# Carré=0 Croix=1 Rond=2 Triangle=3, L2/R2 sur les axes 3/4, stick droit 2/5.
# D'après SDL_GameControllerDB (GUID version 0x0111, pilote générique).
DUALSENSE_GENERIQUE = {
    "input_y_btn": "0", "input_b_btn": "1", "input_a_btn": "2", "input_x_btn": "3",
    "input_l_btn": "4", "input_r_btn": "5",
    "input_select_btn": "8", "input_start_btn": "9",
    "input_l3_btn": "10", "input_r3_btn": "11",
    "input_l2_axis": "+3", "input_r2_axis": "+4",
    "input_up_btn": "h0up", "input_down_btn": "h0down",
    "input_left_btn": "h0left", "input_right_btn": "h0right",
    "input_l_x_plus_axis": "+0", "input_l_x_minus_axis": "-0",
    "input_l_y_plus_axis": "+1", "input_l_y_minus_axis": "-1",
    "input_r_x_plus_axis": "+2", "input_r_x_minus_axis": "-2",
    "input_r_y_plus_axis": "+5", "input_r_y_minus_axis": "-5",
}


def ident(nom, vid=None, pid=None):
    d = {"input_device": nom}
    if vid is not None:
        d["input_vendor_id"] = str(vid)
        d["input_product_id"] = str(pid)
    return d


SELECTION = [
    # --- Xbox (pilote xpad) ---------------------------------------------------
    ("Xbox", "Microsoft X-Box 360 pad.cfg", {}),
    ("Xbox", "Xbox_360_Wireless_Receiver.cfg", {}),
    ("Xbox", "Microsoft_X-Box_One_pad.cfg", {}),
    ("Xbox", "Microsoft_X-Box_One_pad_(Firmware_2015).cfg", {}),
    ("Xbox", "Microsoft_X-Box_One_S_pad.cfg", {}),
    ("Xbox", "Microsoft_X-Box_One_S_pad_v2.cfg", {}),
    ("Xbox", "Microsoft_X-Box_Series_XS_pad.cfg", {}),
    # Clones XInput (dont beaucoup de manettes SNES sans fil en mode PC).
    ("Xbox", "Generic X-Box pad.cfg", {}),
    # --- PlayStation ----------------------------------------------------------
    ("PlayStation", "Sony-PlayStation3-DualShock3-Controller-USB.cfg", {}),
    ("PlayStation", "SHANWAN PS3 GamePad.cfg", {}),
    ("PlayStation", "Gasia_PS_Gamepad_USB.cfg", {}),
    ("PlayStation", "Sony DualShock 4 Controller.cfg", {}),
    ("PlayStation", "Sony Interactive Entertainment DUALSHOCK4 USB Wireless Adaptor.cfg", {}),
    ("PlayStation", None, dict(ident("Sony Interactive Entertainment DualSense Wireless Controller", 1356, 3302),
                               input_device_display_name="Sony DualSense (pilote générique)", **DUALSENSE_GENERIQUE)),
    ("PlayStation", None, dict(ident("DualSense Wireless Controller", 1356, 3302),
                               input_device_display_name="Sony DualSense Bluetooth (pilote générique)", **DUALSENSE_GENERIQUE)),
    # --- Nintendo Switch et compatibles --------------------------------------
    ("Switch", "Nintendo Switch Pro Controller.cfg", {"_seulement": "Nintendo Switch Pro Controller"}),
    ("Switch", None, dict(ident("Pro Controller", 1406, 8201),
                          input_device_display_name="Switch Pro Controller Bluetooth (pilote générique)", **SWITCH_HID_SIMPLE)),
    ("Switch", None, dict(ident("Nintendo Co., Ltd. Pro Controller", 1406, 8201),
                          input_device_display_name="Switch Pro Controller USB (pilote générique)", **SWITCH_HID_SIMPLE)),
    ("Switch", "Nintendo Switch - SNES Controller.cfg", {}),
    ("Switch", "PowerA NSW wired controller.cfg", {}),
    ("Switch", "PowerA_Wired_Switch_Controller_-_BoTW_Edition.cfg", {}),
    ("Switch", "HORIPAD S.cfg", {}),
    # --- 8BitDo ---------------------------------------------------------------
    ("8BitDo", "8BitDo_SN30_Pro+_USB.cfg", {}),
    ("8BitDo", "8BitDo_SN30_Pro+_BT_B.cfg", {}),
    ("8BitDo", "8Bitdo_Pro_SN30_USB.cfg", {}),
    ("8BitDo", "8Bitdo_Pro_SN30_BT_B.cfg", {}),
    ("8BitDo", "8Bitdo_Pro_SF30_USB.cfg", {}),
    ("8BitDo", "8Bitdo_Pro_SF30_BT_B.cfg", {}),
    ("8BitDo", "8BitDo_Pro2_BT_D.cfg", {}),
    ("8BitDo", "8Bitdo_SN30_GP_USB.cfg", {}),
    ("8BitDo", "8Bitdo_SN30_GP_BT.cfg", {}),
    ("8BitDo", "8Bitdo_24G_SN30_USB.cfg", {}),
    ("8BitDo", "8Bitdo_24G_SF30_USB.cfg", {}),
    ("8BitDo", "8Bitdo_SN30_USB.cfg", {}),
    ("8BitDo", "8Bitdo_SF30_USB.cfg", {}),
    ("8BitDo", "8Bitdo_SN30_BT.cfg", {}),
    ("8BitDo", "8Bitdo_SF30_BT.cfg", {}),
    ("8BitDo", "8BitDo_M30.cfg", {}),
    ("8BitDo", "8BitDo_M30_BT_B.cfg", {}),
    ("8BitDo", "8BitDo_8BitDo_Lite_2.cfg", {}),
    ("8BitDo", "8BitDo_Zero2_gamepad_BT.cfg", {}),
    ("8BitDo", "8BitDo_Ultimate_Wired_Controller.cfg", {}),
    ("8BitDo", "8BitDo_Ultimate_C_Wired_Controller.cfg", {}),
    ("8BitDo", "8BitDo_Ultimate_C_2.4G_Wireless_Controller_DInput.cfg", {}),
    ("8BitDo", "8BitDo_Ultimate_2C_Wireless_Controller_USB.cfg", {}),
    # --- Manettes SNES USB génériques -----------------------------------------
    ("SNES USB", None, dict(ident("USB Gamepad ", 121, 17),
                            input_device_display_name="Manette SNES USB générique (DragonRise)", **SNES_DINPUT)),
    ("SNES USB", None, dict(ident("DragonRise Inc.   Generic   USB  Joystick  ", 121, 17),
                            input_device_display_name="Manette SNES USB générique (DragonRise)", **SNES_DINPUT)),
    ("SNES USB", "USB_gamepad.cfg", {}),
    ("SNES USB", "iNNEXT SNES Gamepad.cfg", {}),
    ("SNES USB", "Twin_USB_Joystick.cfg", {}),
]

# Identifiants des encodeurs de sticks arcade courants : on ne livre JAMAIS de
# profil qui les vise, les sticks déjà configurés sur la carte restent maîtres.
ARCADE_INTERDITS = {
    (0x0079, 0x0006),  # DragonRise « Generic USB Joystick » (zero delay)
    (0x16C0, 0x05E1),  # Xin-Mo Dual Arcade
    (0xD209, 0x0301), (0xD209, 0x0401),  # Ultimarc I-PAC / Ultrastik
    (0x0E8F, 0x3013),  # HuiJia
}

# Correspondance RetroArch -> EmulationStation (noms de RetroPie).
RA_VERS_ES = [
    ("up", "up"), ("down", "down"), ("left", "left"), ("right", "right"),
    ("start", "start"), ("select", "select"),
    ("a", "a"), ("b", "b"), ("x", "x"), ("y", "y"),
    ("l", "leftshoulder"), ("r", "rightshoulder"),
    ("l2", "lefttrigger"), ("r2", "righttrigger"),
    ("l3", "leftthumb"), ("r3", "rightthumb"),
    ("l_y_minus", "leftanalogup"), ("l_y_plus", "leftanalogdown"),
    ("l_x_minus", "leftanalogleft"), ("l_x_plus", "leftanalogright"),
    ("r_y_minus", "rightanalogup"), ("r_y_plus", "rightanalogdown"),
    ("r_x_minus", "rightanalogleft"), ("r_x_plus", "rightanalogright"),
]

# Raccourcis ajoutés par RetroPie (configscripts/retroarch.sh) : touche hotkey +
# bouton. On les recopie pour que le comportement soit identique.
RACCOURCIS_RETROPIE = [
    ("select", "input_enable_hotkey"),
    ("start", "input_exit_emulator"),
    ("x", "input_menu_toggle"),
    ("b", "input_reset"),
    ("l", "input_load_state"),
    ("r", "input_save_state"),
    ("left", "input_state_slot_decrease"),
    ("right", "input_state_slot_increase"),
]

HAT = {"up": 1, "right": 2, "down": 4, "left": 8}


def lire_cfg(chemin):
    """Lit un .cfg RetroArch (clé = "valeur"), lignes commentées ignorées."""
    d = {}
    with open(chemin, encoding="utf-8") as f:
        for ligne in f:
            m = re.match(r'^\s*([A-Za-z0-9_]+)\s*=\s*"(.*)"\s*$', ligne)
            if m:
                d[m.group(1)] = m.group(2)
    return d


def decouper_alias(d):
    """Un profil par nom : input_device + input_device_altN."""
    commun = {k: v for k, v in d.items() if not re.search(r"_alt\d+$", k)}
    profils = [commun]
    n = 1
    while "input_device_alt%d" % n in d:
        p = dict(commun)
        p["input_device"] = d["input_device_alt%d" % n]
        for cle in ("input_vendor_id", "input_product_id"):
            alt = "%s_alt%d" % (cle, n)
            if alt in d:
                p[cle] = d[alt]
        profils.append(p)
        n += 1
    return profils


def entree(d, nom):
    """Renvoie (type, valeur RetroArch) pour un bouton : btn d'abord, sinon axe."""
    if d.get("input_%s_btn" % nom, "").strip():
        return "btn", d["input_%s_btn" % nom]
    if d.get("input_%s_axis" % nom, "").strip():
        return "axis", d["input_%s_axis" % nom]
    return None, None


def nom_fichier(nom):
    # Même règle que RetroPie : ${DEVICE_NAME//[:><?\"\/\\|*]/}.cfg
    return re.sub(r'[:><?"/\\|*]', "", nom) + ".cfg"


def guid(d):
    """GUID SDL 2.0.10 (Linux, USB) avec version 0 : sert seulement à rendre
    l'entrée unique, EmulationStation retombe sur le nom de la manette."""
    if "input_vendor_id" not in d:
        nom = d["input_device"].encode("utf-8")[:12].ljust(12, b"\0")
        return "05000000" + nom.hex()
    le = lambda n: "%02x%02x" % (n & 0xFF, n >> 8)
    vid, pid = int(d["input_vendor_id"]), int(d["input_product_id"])
    return "03000000%s0000%s000000000000" % (le(vid), le(pid))


def vers_es(d):
    """Construit l'élément <inputConfig> EmulationStation."""
    conf = ET.Element("inputConfig", type="joystick",
                      deviceName=d["input_device"], deviceGUID=guid(d))
    for ra, es in RA_VERS_ES:
        t, v = entree(d, ra)
        if t is None:
            continue
        if t == "btn" and v.startswith("h"):
            m = re.match(r"h(\d+)(up|down|left|right)$", v)
            if not m:
                continue
            attrs = dict(type="hat", id=m.group(1), value=str(HAT[m.group(2)]))
        elif t == "btn":
            attrs = dict(type="button", id=v, value="1")
        else:
            attrs = dict(type="axis", id=v.lstrip("+-"), value="-1" if v.startswith("-") else "1")
        ET.SubElement(conf, "input", name=es, **attrs)
    return conf


def vers_ra(d, famille, source):
    lignes = [
        "# Profil préinstallé par raspberrypi-retropie-console (%s)." % famille,
        "# Source : %s" % (
            "libretro/retroarch-joypad-autoconfig@%s udev/%s (MIT)" % (LIBRETRO_COMMIT[:7], source)
            if source else "écrit pour ce dépôt, voir docs/manettes.md"),
        "# Raccourcis RetroPie ajoutés : Select = hotkey (Select+Start quitte le jeu).",
    ]
    ordre = ["input_driver", "input_device", "input_device_display_name",
             "input_vendor_id", "input_product_id"]
    vus = set()
    for cle in ordre:
        if cle in d:
            lignes.append('%s = "%s"' % (cle, d[cle]))
            vus.add(cle)
    for cle in sorted(d):
        if cle in vus or cle.startswith("_"):
            continue
        # Le menu RetroArch passe par hotkey + X, comme chez RetroPie.
        if cle.startswith("input_menu_toggle") or cle.startswith("input_screenshot"):
            continue
        if not d[cle].strip():
            continue
        lignes.append('%s = "%s"' % (cle, d[cle]))
    for bouton, action in RACCOURCIS_RETROPIE:
        t, v = entree(d, bouton)
        if t:
            lignes.append('%s_%s = "%s"' % (action, t, v))
    return "\n".join(lignes) + "\n"


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    udev = sys.argv[1]
    sortie_ra = os.path.join(SORTIE, "retroarch")
    os.makedirs(sortie_ra, exist_ok=True)
    for ancien in os.listdir(sortie_ra):
        if ancien.endswith(".cfg"):
            os.remove(os.path.join(sortie_ra, ancien))

    racine = ET.Element("inputList")
    noms, cles = set(), set()
    for famille, source, surcharges in SELECTION:
        if source:
            base = lire_cfg(os.path.join(udev, source))
            profils = decouper_alias(base)
        else:
            profils = [{}]
        seulement = surcharges.get("_seulement")
        for p in profils:
            p = dict(p)
            p.update({k: v for k, v in surcharges.items() if not k.startswith("_")})
            p["input_driver"] = "udev"
            if seulement and p["input_device"] != seulement:
                continue
            nom = p.get("input_device", "").strip()
            if not nom:
                sys.exit("ERREUR : %s n'a pas de input_device" % source)
            for obligatoire in ("up", "down", "left", "right", "a", "b", "start", "select"):
                if entree(p, obligatoire)[0] is None:
                    sys.exit("ERREUR : %s (%s) sans bouton %s" % (nom, source, obligatoire))
            if "input_vendor_id" in p:
                cle = (int(p["input_vendor_id"]), int(p["input_product_id"]))
                if cle in ARCADE_INTERDITS:
                    sys.exit("ERREUR : %s vise un encodeur arcade %04x:%04x" % ((nom,) + cle))
            else:
                cle = None
            if (cle, nom) in cles:
                sys.exit("ERREUR : doublon %s" % nom)
            cles.add((cle, nom))
            fichier = nom_fichier(p["input_device"])
            es = vers_es(p)
            if nom in noms:
                # Même nom, autres identifiants (USB / Bluetooth) : RetroArch les
                # départage par vendor/product ; EmulationStation ne garde que le
                # premier bloc de ce nom, il faut donc les mêmes boutons.
                fichier = fichier[:-4] + " (%04x-%04x).cfg" % cle
                premier = [c for c in racine if c.get("deviceName") == nom][0]
                if [i.attrib for i in premier] != [i.attrib for i in es]:
                    print("ATTENTION : %s (%s) diffère du premier profil de ce nom pour ES" % (nom, source))
            else:
                noms.add(nom)
                racine.append(es)
            with open(os.path.join(sortie_ra, fichier), "w", encoding="utf-8") as f:
                f.write(vers_ra(p, famille, source))

    if hasattr(ET, "indent"):
        ET.indent(racine, "  ")
    xml = ET.tostring(racine, encoding="unicode")
    with open(os.path.join(SORTIE, "es_input-manettes.xml"), "w", encoding="utf-8") as f:
        f.write('<?xml version="1.0"?>\n')
        f.write("<!-- Généré par scripts/generer-manettes.py : ne pas éditer à la main. -->\n")
        f.write(xml + "\n")
    print("%d profils RetroArch, %d blocs EmulationStation dans %s"
          % (len(os.listdir(sortie_ra)), len(racine), os.path.normpath(SORTIE)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
