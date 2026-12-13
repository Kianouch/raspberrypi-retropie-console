#!/usr/bin/env python3
"""lib-manettes.py — aide de installer-manettes.sh et identifier-manette.sh.

Sous-commandes (python 3.7 de Raspbian buster, bibliothèque standard seule) :

  plan <profils_ra> <dossier_autoconfig> [<autre dossier>...]
      Pour chaque profil du dépôt, dit s'il peut être ajouté ou pourquoi il est
      laissé de côté. Sortie TSV : action  fichier  nom  raison

  es <es_input.cfg> <es_input-manettes.xml> <sortie> <commande_onfinish>
      Écrit dans <sortie> une copie d'es_input.cfg complétée par les blocs de
      manettes absents (même nom ou même GUID déjà là = on ne touche pas).
      Affiche un nom par bloc ajouté.

  connectees <es_input.cfg> [<dossier_autoconfig>...]
      Liste les manettes branchées (d'après /proc/bus/input/devices), le
      profil RetroArch qui les prendra et si EmulationStation les connaît.
"""

import glob
import os
import re
import sys
import xml.etree.ElementTree as ET


def lire_cfg(chemin):
    d = {}
    try:
        with open(chemin, encoding="utf-8", errors="replace") as f:
            for ligne in f:
                m = re.match(r'^\s*([A-Za-z0-9_]+)\s*=\s*"?(.*?)"?\s*$', ligne)
                if m and not ligne.lstrip().startswith("#"):
                    d[m.group(1)] = m.group(2)
    except OSError:
        pass
    return d


def ident(d):
    """(nom, vid, pid) d'un profil ; vid/pid en int ou None."""
    try:
        vid = int(d.get("input_vendor_id", ""))
        pid = int(d.get("input_product_id", ""))
    except ValueError:
        vid = pid = None
    return d.get("input_device"), vid, pid


def profils_existants(dossiers):
    """Tous les .cfg actifs des dossiers d'autoconfig (et sous-dossier udev)."""
    vus, res = set(), []
    for dossier in dossiers:
        for motif in ("*.cfg", "udev/*.cfg"):
            for f in sorted(glob.glob(os.path.join(dossier, motif))):
                reel = os.path.realpath(f)
                if reel in vus:
                    continue
                vus.add(reel)
                res.append((f, lire_cfg(f)))
    return res


def cmd_plan(source, cible, *autres):
    existants = profils_existants([cible] + list(autres))
    for fichier in sorted(os.listdir(source)):
        if not fichier.endswith(".cfg"):
            continue
        nom, vid, pid = ident(lire_cfg(os.path.join(source, fichier)))
        raison = None
        if os.path.lexists(os.path.join(cible, fichier)):
            raison = "un fichier du même nom existe déjà"
        else:
            for chemin, d in existants:
                n, v, p = ident(d)
                if n is not None and n == nom:
                    raison = "déjà configurée par %s" % os.path.basename(chemin)
                    break
                if vid is not None and (v, p) == (vid, pid):
                    raison = "%s vise déjà %04x:%04x" % (os.path.basename(chemin), vid, pid)
                    break
        action = "garde" if raison else "ajoute"
        print("\t".join([action, fichier, nom or "", raison or ""]))


def cmd_es(es_input, fragment, sortie, commande):
    try:
        arbre = ET.parse(es_input)
        racine = arbre.getroot()
    except FileNotFoundError:
        racine = ET.Element("inputList")
        act = ET.SubElement(racine, "inputAction", type="onfinish")
        ET.SubElement(act, "command").text = commande
        arbre = ET.ElementTree(racine)
    noms = {c.get("deviceName") for c in racine.findall("inputConfig")}
    guids = {c.get("deviceGUID") for c in racine.findall("inputConfig")}
    for bloc in ET.parse(fragment).getroot().findall("inputConfig"):
        if bloc.get("deviceName") in noms or bloc.get("deviceGUID") in guids:
            continue
        racine.append(bloc)
        print(bloc.get("deviceName"))
    if hasattr(ET, "indent"):
        ET.indent(arbre, "  ")
    arbre.write(sortie, encoding="utf-8", xml_declaration=True)
    ET.parse(sortie)  # relecture : lève une erreur si le fichier est invalide


def manettes_branchees():
    """Périphériques evdev qui ont un gestionnaire jsN."""
    try:
        texte = open(os.environ.get("PROC_INPUT_DEVICES", "/proc/bus/input/devices"), encoding="utf-8", errors="replace").read()
    except OSError:
        return []
    res = []
    for bloc in texte.strip().split("\n\n"):
        nom = re.search(r'^N: Name="(.*)"$', bloc, re.M)
        ids = re.search(r"^I: Bus=(\w+) Vendor=(\w+) Product=(\w+) Version=(\w+)", bloc, re.M)
        hdl = re.search(r"^H: Handlers=(.*)$", bloc, re.M)
        if nom and ids and hdl and re.search(r"\bjs\d+", hdl.group(1)):
            res.append((nom.group(1), int(ids.group(1), 16), int(ids.group(2), 16),
                        int(ids.group(3), 16), int(ids.group(4), 16)))
    return res


def cmd_connectees(es_input, *dossiers):
    try:
        es = ET.parse(es_input).getroot().findall("inputConfig")
    except (OSError, ET.ParseError):
        es = []
    noms_es = {c.get("deviceName") for c in es}
    existants = profils_existants(list(dossiers))
    branchees = manettes_branchees()
    if not branchees:
        print("Aucune manette branchée (rien dans /proc/bus/input/devices avec un jsN).")
        return
    for nom, bus, vid, pid, ver in branchees:
        print('Manette : "%s"' % nom)
        print("  identifiants : %04x:%04x  (bus %s, version %04x)"
              % (vid, pid, {3: "USB", 5: "Bluetooth"}.get(bus, "%04x" % bus), ver))
        # Même règle que RetroArch : vendor+product = 3 points, nom = 2.
        meilleur, score_max = None, 0
        for chemin, d in existants:
            n, v, p = ident(d)
            score = (3 if v is not None and (v, p) == (vid, pid) else 0) + (2 if n == nom else 0)
            if score > score_max:
                meilleur, score_max = chemin, score
        if meilleur:
            precision = {5: "nom + identifiants", 3: "identifiants seuls", 2: "nom seul"}[score_max]
            print("  profil RetroArch : %s  (%s)" % (os.path.basename(meilleur), precision))
        else:
            print("  profil RetroArch : AUCUN")
        print("  EmulationStation : %s" % ("connue" if nom in noms_es else "INCONNUE"))
        if not meilleur or nom not in noms_es:
            print("  -> la configurer une fois dans EmulationStation (Start > Configure Input)")


def main(argv):
    cmds = {"plan": (cmd_plan, 2), "es": (cmd_es, 4), "connectees": (cmd_connectees, 1)}
    if len(argv) < 2 or argv[1] not in cmds or len(argv) - 2 < cmds[argv[1]][1]:
        print(__doc__)
        return 2
    cmds[argv[1]][0](*argv[2:])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
