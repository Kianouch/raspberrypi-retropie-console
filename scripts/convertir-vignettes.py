#!/usr/bin/env python3
"""convertir-vignettes.py — range des vignettes libretro-thumbnails (format RetroArch/Lakka)
dans les médias EmulationStation de RetroPie et les branche dans les gamelist.xml.

Par défaut, SIMULATION : rien n'est écrit, le script montre ce qu'il ferait.

Usage :
  # SD montée sur un autre Linux (partition « retropie ») :
  python3 scripts/convertir-vignettes.py --racine /mnt/retropie --vignettes assets/thumbnails \\
      [--playlists DOSSIER_LPL] [--appliquer]
  # en SSH sur le Pi (utilisateur pi, EmulationStation quitté) :
  python3 scripts/convertir-vignettes.py --vignettes ~/thumbnails [--appliquer]

Entrée : <vignettes>/<playlist RetroArch>/{Named_Boxarts,Named_Snaps,Named_Titles}/<libellé>.png
Sortie : downloaded_media/<système>/covers/<rom>.png       jaquette (écran-titre à défaut)
         downloaded_media/<système>/screenshots/<rom>.png  capture
         gamelist.xml, par défaut on COMBLE LES TROUS seulement : <thumbnail> vide = jaquette,
         <image> vide = capture (sinon jaquette). Une balise déjà remplie (capture Skyscraper…) ne bouge pas.
         <video> et les vidéos ne sont JAMAIS touchées : l'aperçu vidéo en navigation reste.
         <marquee> intact (sauf --titre-en-marquee, et seulement s'il est vide).
         --jaquette-principale : jaquette en <image> et capture en <thumbnail>, même si remplies.

Appariement vignette <-> jeu, du plus sûr au moins sûr (un jeu, une vignette, sinon rien) :
  1. config/vignettes-correspondances.json (ou --correspondances) : "système|rom" -> libellé ;
  2. --playlists : même nom de fichier ROM que dans la playlist Lakka (mslug3.zip = mslug3.zip),
     ou nom court entre parenthèses dans le libellé (« King Of The Monsters (kotmh) ») ;
  3. même nom normalisé (casse, ponctuation, « The », (USA)… ignorés) que la ROM ou le <name> ;
  4. --approche : nom proche (≥ 0,88). Sans l'option, ces cas sont seulement proposés.

Garde-fous : --racine doit être un point de montage (mountpoint) contenant /opt/retropie, monté
en lecture-écriture pour --appliquer ; aucune écriture hors de --racine ; aucun fichier média
existant n'est remplacé (sauf --remplacer-fichiers, l'ancien part dans la sauvegarde) ; chaque
gamelist.xml modifié est sauvegardé dans <racine>/home/pi/sauvegardes-vignettes/<date>/ avec la
liste des fichiers créés. Retour arrière : --restaurer <ce dossier> (rien n'est effacé : les
fichiers créés sont déplacés dans <ce dossier>/retires/).
"""
import argparse
import datetime
import difflib
import filecmp
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

ICI = os.path.dirname(os.path.abspath(__file__))
DEPOT = os.path.dirname(ICI)

# Playlist RetroArch (Lakka) -> dossiers système RetroPie candidats (on traite ceux qui ont un gamelist).
SYSTEMES = {
    "FBNeo - Arcade Games": ["arcade", "fba", "neogeo", "mame-libretro"],
    "Nintendo - Nintendo Entertainment System": ["nes"],
    "Nintendo - Super Nintendo Entertainment System": ["snes"],
    "Nintendo - Game Boy": ["gb"],
    "Nintendo - Game Boy Color": ["gbc"],
    "Nintendo - Game Boy Advance": ["gba"],
    "Sega - Mega Drive - Genesis": ["megadrive", "genesis"],
    "Sega - Master System - Mark III": ["mastersystem"],
    "Sony - PlayStation": ["psx"],
    "Mattel - Intellivision": ["intellivision"],
    "DOOM": ["ports"],
}
KINDS = ("Named_Boxarts", "Named_Snaps", "Named_Titles")
ES_REEL = "/opt/retropie/configs/all/emulationstation"   # ~/.emulationstation est un lien vers ici
ES_ALIAS = ("/home/pi/.emulationstation", "~/.emulationstation")
HOME_PI = "/home/pi"
SEUIL = 0.88


class Arret(Exception):
    pass


def stop(msg):
    raise Arret(msg)


# --------------------------------------------------------------------------- noms
def norm(s):
    s = s.lower()
    s = re.sub(r"\([^)]*\)|\[[^\]]*\]", "", s).replace("&", "and")
    s = re.sub(r",\s*the\b", "", s)
    s = re.sub(r"^the\s+", "", s)
    return re.sub(r"[^a-z0-9]", "", s)


def nom_retroarch(label):
    """Nom de fichier vignette que RetroArch dérive d'un libellé de playlist."""
    return re.sub(r'[&*/:`<>?\\|]', "_", label)


def stem(chemin):
    return os.path.splitext(os.path.basename(chemin.strip()))[0].strip()


# --------------------------------------------------------------------------- chemins
class Racine:
    def __init__(self, racine):
        self.racine = os.path.realpath(racine)
        self.pref = "" if self.racine == "/" else self.racine

    def disque(self, chemin_pi):
        """Chemin vu par le Pi -> chemin sur ce disque, sans suivre les liens absolus de la carte."""
        for a in ES_ALIAS:
            if chemin_pi == a or chemin_pi.startswith(a + "/"):
                chemin_pi = ES_REEL + chemin_pi[len(a):]
        if chemin_pi.startswith("~/"):
            chemin_pi = HOME_PI + chemin_pi[1:]
        return self.pref + chemin_pi

    def verifier(self, chemin_disque):
        """Refuse toute écriture qui sortirait de la racine (lien symbolique absolu, ..)."""
        parent = os.path.dirname(chemin_disque)
        while not os.path.exists(parent):
            parent = os.path.dirname(parent)
        reel = os.path.realpath(parent)
        if self.racine != "/" and not (reel == self.racine or reel.startswith(self.racine + "/")):
            stop(f"{chemin_disque} sortirait de {self.racine} (via {reel}) : refusé.")


def garde_fous(args, R):
    if args.racine != "/":
        if not os.path.isdir(args.racine):
            stop(f"racine introuvable : {args.racine}")
        if not os.path.ismount(R.racine):
            stop(f"{R.racine} n'est pas un point de montage (carte absente ou non montée ?).")
        if args.appliquer:
            opts = subprocess.run(["findmnt", "-no", "OPTIONS", "--target", R.racine],
                                  capture_output=True, text=True).stdout.split(",")
            if "ro" in [o.strip() for o in opts]:
                stop(f"{R.racine} est monté en lecture seule : remonter en rw (après le « go »), "
                     "ou lancer sans --appliquer pour simuler.")
    else:
        if args.appliquer and os.geteuid() == 0:
            stop("sur le Pi, ne pas lancer en root/sudo : les gamelists appartiennent à pi.")
        if args.appliquer and subprocess.run(["pgrep", "-f", "/emulationstation/emulationstation( |$)"],
                                             capture_output=True).returncode == 0:
            stop("EmulationStation tourne et réécrirait les gamelists en quittant : le quitter d'abord.")
    if not os.path.isdir(R.disque("/opt/retropie")):
        stop(f"pas de /opt/retropie sous {R.racine} : est-ce bien la partition système RetroPie ?")
    if not os.path.isdir(R.disque(ES_REEL)):
        stop(f"{ES_REEL} introuvable sous {R.racine}.")


# --------------------------------------------------------------------------- écritures
class Ecrivain:
    def __init__(self, R, appliquer, sauvegarde):
        self.R, self.appliquer, self.sauvegarde = R, appliquer, sauvegarde
        self.crees, self.remplaces, self.gamelists = [], [], []

    def _proprio(self, chemin, modele):
        if os.geteuid() == 0 and os.path.exists(modele):
            st = os.stat(modele)
            os.chown(chemin, st.st_uid, st.st_gid)

    def mkdir(self, d, modele):
        if os.path.isdir(d):
            return
        self.mkdir(os.path.dirname(d), modele)
        self.R.verifier(d)
        if self.appliquer:
            os.mkdir(d)
            self._proprio(d, modele)
            self.crees.append(d)

    def copier(self, src, dst, remplacer, modele):
        """Retourne 'créé', 'identique', 'gardé' ou 'remplacé'."""
        if os.path.lexists(dst):
            if os.path.isfile(dst) and filecmp.cmp(src, dst, shallow=False):
                return "identique"
            if not remplacer:
                return "gardé"
        self.R.verifier(dst)
        etat = "remplacé" if os.path.lexists(dst) else "créé"
        if self.appliquer:
            self.mkdir(os.path.dirname(dst), modele)
            if etat == "remplacé":
                b = os.path.join(self.sauvegarde, "remplaces", os.path.relpath(dst, self.R.racine))
                os.makedirs(os.path.dirname(b), exist_ok=True)
                shutil.move(dst, b)
                self.remplaces.append(dst)
            else:
                self.crees.append(dst)
            shutil.copyfile(src, dst)
            os.chmod(dst, 0o644)
            self._proprio(dst, os.path.dirname(dst))
        return etat

    def gamelist(self, chemin, arbre):
        self.R.verifier(chemin)
        if not self.appliquer:
            return
        b = os.path.join(self.sauvegarde, "gamelists", os.path.relpath(chemin, self.R.racine))
        os.makedirs(os.path.dirname(b), exist_ok=True)
        shutil.copy2(chemin, b)
        st = os.stat(chemin)
        tmp = chemin + ".tmp-vignettes"
        ET.indent(arbre, space="\t")
        arbre.write(tmp, encoding="utf-8", xml_declaration=True)
        os.chmod(tmp, st.st_mode & 0o7777)
        if os.geteuid() == 0:
            os.chown(tmp, st.st_uid, st.st_gid)
        os.replace(tmp, chemin)
        self.gamelists.append(chemin)

    def manifeste(self):
        if not self.appliquer:
            return
        if not (self.crees or self.remplaces or self.gamelists):
            os.rmdir(self.sauvegarde)   # rien changé : pas de sauvegarde vide
            self.sauvegarde = None
            return
        with open(os.path.join(self.sauvegarde, "manifeste.json"), "w") as f:
            json.dump({"racine": self.R.racine, "crees": self.crees, "remplaces": self.remplaces,
                       "gamelists": self.gamelists}, f, indent=1, ensure_ascii=False)


# --------------------------------------------------------------------------- appariement
def lire_playlists(dossier):
    """libellé (nom de fichier vignette) -> nom de la ROM Lakka, par playlist."""
    out = {}
    if not dossier:
        return out
    for f in glob.glob(os.path.join(dossier, "*.lpl")):
        try:
            items = json.load(open(f, encoding="utf-8")).get("items", [])
        except (ValueError, OSError) as e:
            print(f"  ! playlist illisible {f} : {e}")
            continue
        pl = os.path.splitext(os.path.basename(f))[0]
        out[pl] = {nom_retroarch(it.get("label", "")): stem(it.get("path", "")) for it in items}
    return out


def apparier(jeux, labels, sysname, corr, lpl, approche):
    """jeux : [(stem, name)] ; labels : set. Retourne {stem: (label, niveau)}, propositions."""
    res, pris = {}, set()
    nl = {}
    for lab in labels:
        nl.setdefault(norm(lab), []).append(lab)

    def poser(niveau, candidats):
        # candidats : {stem: label}. Un label réclamé par deux jeux = ambigu, on n'en pose aucun.
        compte = {}
        for s, lab in candidats.items():
            compte[lab] = compte.get(lab, 0) + 1
        for s, lab in candidats.items():
            if s in res or lab in pris:
                continue
            if compte[lab] > 1:
                print(f"  ? ambigu ({niveau}) : « {lab} » vise plusieurs jeux, laissé de côté")
                continue
            res[s] = (lab, niveau)
            pris.add(lab)

    # 1. correspondances à la main
    c = {}
    for s, _ in jeux:
        lab = corr.get(f"{sysname}|{s}")
        if lab is not None:
            lab = nom_retroarch(lab)
            if lab in labels:
                c[s] = lab
            else:
                print(f"  ! correspondance {sysname}|{s} -> « {lab} » : vignette absente")
    poser("main", c)
    # 2. même ROM que dans la playlist Lakka, ou nom court entre parenthèses (« … (kotmh) »)
    par_rom = {}
    for lab, rom in lpl.items():
        if lab in labels:
            par_rom.setdefault(rom.casefold(), lab)
    for lab in labels:
        for m in re.findall(r"\(([a-z0-9_]+)\)", lab):
            par_rom.setdefault(m.casefold(), lab)
    poser("rom", {s: par_rom[s.casefold()] for s, _ in jeux if s.casefold() in par_rom})
    # 3. nom normalisé (ROM puis <name>)
    c = {}
    for s, name in jeux:
        if s in res:
            continue
        for k in (norm(s), norm(name or "")):
            if k and len(nl.get(k, [])) == 1:
                c[s] = nl[k][0]
                break
    poser("nom", c)
    # 4. approché
    props = []
    libres = [lab for lab in labels if lab not in pris]
    for s, name in jeux:
        if s in res or not libres:
            continue
        best, lab_b = 0.0, None
        for lab in libres:
            for k in (norm(s), norm(name or "")):
                if k:
                    r = difflib.SequenceMatcher(None, k, norm(lab)).ratio()
                    if r > best:
                        best, lab_b = r, lab
        if best >= SEUIL:
            props.append((s, lab_b, best))
    if approche:
        poser("approché", {s: lab for s, lab, _ in props})
        props = []
    return res, props


# --------------------------------------------------------------------------- gamelist
def trouver_gamelist(R, sysname):
    for p in (f"{HOME_PI}/RetroPie/roms/{sysname}/gamelist.xml", f"{ES_REEL}/gamelists/{sysname}/gamelist.xml"):
        d = R.disque(p)
        if os.path.isfile(d) and not os.path.islink(d):
            return d
    return None


def prefixe_medias(racine_xml):
    """Préfixe déjà utilisé par Skyscraper pour downloaded_media (style des chemins existants)."""
    for el in racine_xml.iter():
        if el.tag in ("image", "thumbnail", "marquee", "video") and el.text:
            m = re.match(r"^(.*?)/downloaded_media/", el.text.strip())
            if m:
                return m.group(1)
    return "/home/pi/.emulationstation"


def poser_balise(jeu, tag, valeur, garder):
    el = jeu.find(tag)
    ancien = el.text.strip() if el is not None and el.text else ""
    if ancien == valeur or (garder and ancien):
        return None
    if el is None:
        el = ET.SubElement(jeu, tag)
    el.text = valeur
    return ancien


# --------------------------------------------------------------------------- restauration
def restaurer(R, dossier, appliquer):
    m = json.load(open(os.path.join(dossier, "manifeste.json"), encoding="utf-8"))
    if os.path.realpath(m["racine"]) != R.racine and R.racine != "/":
        print(f"  (sauvegarde faite avec la racine {m['racine']}, restaurée vers {R.racine})")
    for g in m["gamelists"]:
        rel = os.path.relpath(g, m["racine"])
        src = os.path.join(dossier, "gamelists", rel)
        dst = os.path.join(R.racine, rel)
        R.verifier(dst)
        print(f"  gamelist   {rel}")
        if appliquer:
            st = os.stat(dst)
            shutil.copyfile(src, dst)
            if os.geteuid() == 0:
                os.chown(dst, st.st_uid, st.st_gid)
    for f in reversed(m["crees"]):
        rel = os.path.relpath(f, m["racine"])
        dst = os.path.join(R.racine, rel)
        if os.path.isdir(dst):
            if appliquer and not os.listdir(dst):
                os.rmdir(dst)   # dossier vide créé par nous
            continue
        if os.path.isfile(dst):
            print(f"  retiré     {rel}")
            if appliquer:
                b = os.path.join(dossier, "retires", rel)
                os.makedirs(os.path.dirname(b), exist_ok=True)
                shutil.move(dst, b)
    for f in m["remplaces"]:
        rel = os.path.relpath(f, m["racine"])
        print(f"  remis      {rel}")
        if appliquer:
            dst = os.path.join(R.racine, rel)
            if os.path.isfile(dst):
                b = os.path.join(dossier, "retires", rel)
                os.makedirs(os.path.dirname(b), exist_ok=True)
                shutil.move(dst, b)
            shutil.copyfile(os.path.join(dossier, "remplaces", rel), dst)


# --------------------------------------------------------------------------- principal
def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0],
                                 formatter_class=argparse.RawDescriptionHelpFormatter, epilog=__doc__)
    ap.add_argument("--racine", default="/", help="partition système RetroPie montée (défaut : / , sur le Pi)")
    ap.add_argument("--vignettes", help="dossier <playlist>/Named_*/ (ex. assets/thumbnails)")
    ap.add_argument("--playlists", help="dossier des playlists Lakka .lpl (appariement par nom de ROM)")
    ap.add_argument("--correspondances", default=os.path.join(DEPOT, "config", "vignettes-correspondances.json"))
    ap.add_argument("--approche", action="store_true", help="appliquer aussi les noms proches (≥ 0,88)")
    ap.add_argument("--jaquette-principale", action="store_true",
                    help="jaquette en <image> et capture en <thumbnail> même si déjà remplies (les vidéos restent)")
    ap.add_argument("--titre-en-marquee", action="store_true", help="écran-titre dans <marquee> s'il est vide")
    ap.add_argument("--remplacer-fichiers", action="store_true", help="remplacer un média existant (sauvegardé)")
    ap.add_argument("--systemes", help="limiter à ces systèmes RetroPie, séparés par des virgules")
    ap.add_argument("--restaurer", metavar="DOSSIER", help="annuler un passage d'après sa sauvegarde")
    ap.add_argument("--appliquer", action="store_true", help="écrire pour de vrai (sinon simulation)")
    args = ap.parse_args()

    R = Racine(args.racine)
    garde_fous(args, R)
    mode = "APPLICATION" if args.appliquer else "SIMULATION (rien n'est écrit, --appliquer pour de vrai)"
    print(f"🕹️  convertir-vignettes — {mode}\n    racine : {R.racine}")

    if args.restaurer:
        restaurer(R, os.path.abspath(args.restaurer), args.appliquer)
        print("✅ restauré." if args.appliquer else "(simulation : relancer avec --appliquer)")
        return 0

    if not args.vignettes or not os.path.isdir(args.vignettes):
        stop("--vignettes : dossier des vignettes introuvable.")
    vign = os.path.abspath(args.vignettes)
    if R.racine != "/" and (vign + "/").startswith(R.racine + "/"):
        print("    (vignettes lues depuis la carte elle-même)")
    corr = {}
    if os.path.isfile(args.correspondances):
        corr = {k: v for k, v in json.load(open(args.correspondances, encoding="utf-8")).items()
                if not k.startswith("_")}
    lpls = lire_playlists(args.playlists)
    filtre = set(args.systemes.split(",")) if args.systemes else None

    date = datetime.datetime.now().strftime("%Y-%m-%d_%H%M%S")
    sauvegarde = R.disque(f"{HOME_PI}/sauvegardes-vignettes/{date}")
    n = 1
    while os.path.exists(sauvegarde):
        n += 1
        sauvegarde = R.disque(f"{HOME_PI}/sauvegardes-vignettes/{date}-{n}")
    E = Ecrivain(R, args.appliquer, sauvegarde)
    if args.appliquer:
        R.verifier(sauvegarde)
        os.makedirs(sauvegarde)
    total = {"jeux": 0, "balises": 0, "fichiers": 0, "sans": 0}

    try:
        for pl in sorted(os.listdir(vign)):
            dpl = os.path.join(vign, pl)
            if not os.path.isdir(dpl):
                continue
            cibles = SYSTEMES.get(pl)
            if not cibles:
                print(f"\n⚠️  {pl} : playlist inconnue, ajouter une ligne dans SYSTEMES")
                continue
            img = {k: {os.path.splitext(f)[0]: os.path.join(dpl, k, f)
                       for f in os.listdir(os.path.join(dpl, k)) if f.lower().endswith(".png")}
                   for k in KINDS if os.path.isdir(os.path.join(dpl, k))}
            labels = set().union(*[set(v) for v in img.values()]) if img else set()
            for sysname in cibles:
                if filtre and sysname not in filtre:
                    continue
                gl = trouver_gamelist(R, sysname)
                if not gl:
                    continue
                print(f"\n🎮 {pl} -> {sysname}  ({os.path.relpath(gl, R.racine)})")
                arbre = ET.parse(gl, parser=ET.XMLParser(target=ET.TreeBuilder(insert_comments=True)))
                rx = arbre.getroot()
                jeux_xml = {}
                for g in rx.findall("game"):
                    p = g.findtext("path")
                    if p:
                        jeux_xml.setdefault(stem(p), g)
                jeux = [(s, g.findtext("name")) for s, g in jeux_xml.items()]
                res, props = apparier(jeux, labels, sysname, corr, lpls.get(pl, {}), args.approche)
                pre = prefixe_medias(rx)
                dm = f"{pre}/downloaded_media/{sysname}"
                modele = os.path.dirname(gl)
                modif = False
                videos_avant = [ET.tostring(v) for v in rx.iter("video")]
                for s in sorted(res, key=str.casefold):
                    lab, niveau = res[s]
                    g = jeux_xml[s]
                    box = img.get("Named_Boxarts", {}).get(lab)
                    snap = img.get("Named_Snaps", {}).get(lab)
                    titre = img.get("Named_Titles", {}).get(lab)
                    cover = box or titre
                    second = snap or (titre if cover != titre else None)
                    if args.jaquette_principale:
                        # jaquette en image principale, capture en vignette (remplace l'existant)
                        plan = [(cover, "covers", "image", False), (second, "screenshots", "thumbnail", False)]
                    else:
                        # par défaut : on comble les trous, rien d'existant ne bouge (vidéos comprises).
                        # <thumbnail> = jaquette (convention Skyscraper) ; <image> = capture, sinon jaquette.
                        plan = [(cover, "covers", "thumbnail", True),
                                (snap, "screenshots", "image", True) if snap else (cover, "covers", "image", True)]
                    notes = []
                    for src, sous, tag, combler in plan:
                        if not src:
                            continue
                        el = g.find(tag)
                        if combler and el is not None and (el.text or "").strip():
                            notes.append(f"{tag}:déjà là")
                            continue
                        pi = f"{dm}/{sous}/{s}.png"
                        etat = E.copier(src, R.disque(pi), args.remplacer_fichiers, modele)
                        total["fichiers"] += etat in ("créé", "remplacé")
                        if poser_balise(g, tag, pi, False) is not None:
                            modif = True
                            total["balises"] += 1
                        notes.append(f"{tag}:{etat}")
                    if args.titre_en_marquee and titre:
                        el = g.find("marquee")
                        if el is None or not (el.text or "").strip():
                            pi = f"{dm}/marquees/{s}.png"
                            etat = E.copier(titre, R.disque(pi), args.remplacer_fichiers, modele)
                            total["fichiers"] += etat in ("créé", "remplacé")
                            poser_balise(g, "marquee", pi, False)
                            modif = True
                            total["balises"] += 1
                            notes.append(f"marquee:{etat}")
                    total["jeux"] += 1
                    print(f"  ✓ [{niveau:8}] {s}  <-  {lab}   ({', '.join(notes)})")
                for s, lab, r in props:
                    print(f"  ~ proposé : {s}  <-  {lab}  ({r:.2f}) : --approche ou correspondances.json")
                sans = [s for s in jeux_xml if s not in res and s not in {p[0] for p in props}]
                total["sans"] += len(sans)
                if sans:
                    print(f"  · sans vignette : {len(sans)} jeu(x) : {', '.join(sorted(sans, key=str.casefold)[:12])}"
                          + (" …" if len(sans) > 12 else ""))
                restes = sorted(labels - {lab for lab, _ in res.values()} - {p[1] for p in props})
                if restes:
                    print(f"  · vignettes sans jeu ici : {len(restes)} ({', '.join(restes[:6])}"
                          + (" …)" if len(restes) > 6 else ")"))
                if [ET.tostring(v) for v in rx.iter("video")] != videos_avant:
                    stop(f"{gl} : les balises <video> auraient changé, refusé.")   # ne doit jamais arriver
                if modif:
                    E.gamelist(gl, arbre)
    finally:
        E.manifeste()   # même après un ARRÊT : la liste des fichiers créés est gardée
    print(f"\n📊 {total['jeux']} jeux habillés, {total['fichiers']} fichiers à écrire, "
          f"{total['balises']} balises changées, {total['sans']} jeux restés sans vignette.")
    if args.appliquer and E.sauvegarde is None:
        print("👌 tout était déjà en place : rien changé.")
    elif args.appliquer:
        sauvegarde = E.sauvegarde
        print(f"💾 sauvegarde : {os.path.relpath(sauvegarde, R.racine) if R.racine != '/' else sauvegarde}\n"
              f"   retour arrière : --restaurer {sauvegarde}")
    else:
        print("🧪 simulation terminée : rien n'a été écrit.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Arret as e:
        print(f"ARRÊT : {e}", file=sys.stderr)
        sys.exit(1)
