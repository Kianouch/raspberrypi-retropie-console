# Clavier du Raspberry Pi 400 sous RetroPie

Symptôme de départ : le clavier intégré ne permet pas de naviguer dans les menus.
On ne sait pas encore si c'est dans EmulationStation (ES), dans le menu de
RetroArch, ou les deux. Ce document explique comment trouver la cause, puis
comment installer une config clavier propre, et comment revenir en arrière.

> Tout ce qui suit a été écrit à partir des sources de RetroPie-Setup,
> EmulationStation (fork RetroPie) et RetroArch, et testé sur une copie simulée
> de l'arborescence RetroPie. **Rien n'a encore été vérifié sur le Pi lui-même.**

## Comment le clavier est configuré dans RetroPie

```
EmulationStation ──écrit──▶ ~/.emulationstation/es_input.cfg      (ES lit ce fichier)
        │
        └─ après chaque config, lance inputconfiguration.sh
                   │
                   └──écrit──▶ /opt/retropie/configs/all/retroarch.cfg  (touches de RetroArch)
                                      ▲
         configs/<système>/retroarch.cfg peut redéfinir des touches pour un système
```

- **ES** : le bloc `<inputConfig type="keyboard" deviceGUID="-1">` d'`es_input.cfg`
  donne une touche par bouton (codes SDL2). S'il n'y a **pas** de bloc clavier,
  ES utilise sa config de secours : flèches, Entrée = A (valider), Échap = B
  (retour), F1 = Start, F2 = Select.
- **RetroArch** ne lit pas `es_input.cfg`. C'est `inputconfiguration.sh` qui
  recopie la config d'ES dans `retroarch.cfg`, **seulement** quand on configure
  le clavier dans ES (menu *Configure Input*). Si ça n'a jamais été fait, RetroArch
  garde ses touches d'origine.
- RetroPie ajoute des raccourcis sur certains boutons (avec la touche *hotkey*,
  qui est Select par défaut) : voir le tableau plus bas.
- Dans le menu de RetroArch, les versions récentes acceptent aussi toujours
  Entrée (valider), Retour arrière (retour) et les flèches. À confirmer sur la
  version installée.

## 1. Diagnostic (lecture seule)

Sur le Pi, en SSH, en tant qu'utilisateur `pi` :

```bash
git clone https://github.com/Kianouch/raspberrypi-retropie-console.git
cd raspberrypi-retropie-console
bash scripts/diag-clavier.sh | less -R
```

Pas de réseau sur le Pi ? Copier le dossier `scripts/` (et `config/`) avec
`scp -r` depuis un autre ordinateur.

Le script **ne modifie rien**. Il affiche :

| Section | Ce qu'on regarde |
|---|---|
| 1. Machine | modèle (`/proc/device-tree/model`), système, RetroPie, RetroArch, groupes de l'utilisateur |
| 2. Clavier matériel | `lsusb`, périphériques du noyau (`/proc/bus/input/devices`), `/dev/input/by-id`, droits de lecture |
| 3. Disposition | `/etc/default/keyboard` (AZERTY, QWERTY…) |
| 4. EmulationStation | ES lancé ou non, périphériques et bloc clavier d'`es_input.cfg` (touches décodées), doublons, `es_log.txt` |
| 5. RetroArch | `input_driver`, `input_joypad_driver`, hotkey, touches du joueur 1, touches partagées, surcharges par système, `autoconf.cfg`, dernier `runcommand.log` |
| 6. Ce qui saute aux yeux | la liste des anomalies trouvées automatiquement |

### Pistes et comment les reconnaître

| Piste | Signe dans le diagnostic | Remède |
|---|---|---|
| Bloc clavier d'ES incomplet ou faux (ex. pas de `down`, deux boutons sur Entrée) | section 4 + alerte « Entrée absente » / « Touches utilisées deux fois » | installer la config de référence |
| Clavier jamais configuré dans ES | « Pas de bloc clavier » ; RetroArch garde ses touches d'origine | installer la config de référence |
| Recopie ES → RetroArch désactivée | `autoconf.cfg` contient `disable = 1` | remettre `disable = "0"` (avec vim) puis installer |
| Pilote d'entrée de RetroArch | `input_driver` autre que `udev` (souvent `x`, laissé par un « Enregistrer la configuration » de RetroArch) : sans bureau X, RetroArch ne lit plus le clavier | `installer-clavier.sh --appliquer` le remet à `udev` (avec sauvegarde) |
| Droits sur `/dev/input` | `pi` absent du groupe `input`, ou events illisibles | `sudo usermod -aG input pi` puis redémarrer |
| Un système redéfinit les touches | « Surcharges par système » non vide | retirer les lignes `input_player1_*` du fichier du système |
| Clavier non vu par le noyau | aucun périphérique `kbd` | problème matériel ou de câble interne, pas de config |
| Disposition AZERTY | touches `a`, `q`, `z`, `w`, `m` dans `retroarch.cfg` (ex. RetroArch par défaut : B = `z`, Y = `a`, L = `q`, R = `w`) | la config de référence n'utilise que des lettres identiques en AZERTY et QWERTY |

## 2. Config de référence

Fichier : [`config/clavier-reference.conf`](../config/clavier-reference.conf)
(une ligne `bouton = touche`, facile à modifier).

Le clavier de la console est **AZERTY**. Point piégeux : EmulationStation
nomme les touches selon la disposition (codes SDL), alors que RetroArch avec
le pilote `udev` les nomme selon leur **position physique en QWERTY**. Sur un
AZERTY, `a` dans `retroarch.cfg` est donc la touche marquée **Q**, `z` celle
marquée **W**, `q` celle marquée **A**… et une même ligne de config peut
désigner deux touches différentes dans ES et dans RetroArch. Ça peut suffire à
expliquer des menus « qui ne marchent pas ». Le profil de référence n'utilise
que des lettres placées au même endroit en AZERTY et en QWERTY (C, X, D, S, V,
B) : la lettre écrite sur la touche est la bonne partout.

Les boutons suivent la disposition de RetroArch (B/A en bas, Y/X au-dessus),
décalée d'une touche vers la droite pour éviter A, Q, Z, W, Y et M qui changent
de place selon la disposition, et sans reprendre de raccourci par défaut de
RetroArch (E, R, F, H, P, Espace…).

| Bouton | Touche | Dans ES | En jeu (RetroArch) |
|---|---|---|---|
| Croix | ⬆️⬇️⬅️➡️ flèches | se déplacer | croix |
| A | **C** | valider | A |
| B | **X** | retour | B |
| X | **D** | — | X |
| Y | **S** | — | Y |
| L | **V** | page précédente | L |
| R | **B** | page suivante | R |
| Start | **Entrée** | menu principal | Start |
| Select | **Maj droite** | options | Select, et **hotkey** |

Raccourcis RetroArch (tenir **Maj droite** puis appuyer) :

| Combinaison | Action |
|---|---|
| Maj droite + Entrée | quitter le jeu |
| Maj droite + D | menu RetroArch |
| Maj droite + X | reset |
| Maj droite + B | sauvegarde rapide |
| Maj droite + V | chargement rapide |
| Maj droite + ⬅️ / ➡️ | emplacement de sauvegarde −/+ |

### Variante « Entrée = valider »

Si on préfère Entrée pour valider dans ES (moins pratique en jeu) :

```
a     = enter
b     = backspace
start = tab
```

Les noms de touches possibles sont dans [`scripts/lib-touches.sh`](../scripts/lib-touches.sh).

## 3. Installation (avec sauvegarde)

1. Lancer le diagnostic et noter ce qu'il trouve (section 1).
2. **Quitter EmulationStation** (Start > *Quit* > *Quit EmulationStation*, ou en
   SSH : `killall emulationstation`). Sinon ES réécrit `es_input.cfg` en quittant.
3. Simulation (n'écrit rien) :
   ```bash
   bash scripts/installer-clavier.sh
   ```
4. Installation :
   ```bash
   bash scripts/installer-clavier.sh --appliquer
   ```
   - copie `es_input.cfg`, `es_temporaryinput.cfg`, `configs/all/retroarch.cfg`
     et `autoconf.cfg` dans `~/sauvegardes-clavier/<date>/` (avec un `MANIFEST`) ;
   - remplace **uniquement** le bloc clavier d'`es_input.cfg` (les manettes restent) ;
   - lance `inputconfiguration.sh` de RetroPie, comme ES le fait lui-même ;
   - affiche les lignes changées dans `retroarch.cfg`.
5. Relancer ES (`emulationstation`) ou redémarrer (`sudo reboot`).

Le script refuse de tourner en `sudo`, si ES est lancé, si le profil est
invalide (touche inconnue, touche en double, bouton obligatoire manquant) ou si
`autoconf.cfg` bloque la recopie.

Avec un autre profil : `bash scripts/installer-clavier.sh --appliquer mon-profil.conf`.

## 4. Tests

Dans ES :
- [ ] les flèches déplacent la sélection dans la liste des systèmes et des jeux ;
- [ ] C entre dans un système, X revient en arrière ;
- [ ] Entrée ouvre le menu principal, on peut s'y déplacer et en sortir.

Dans un jeu RetroArch (ex. NES ou SNES) :
- [ ] les flèches et C/X fonctionnent en jeu ;
- [ ] Maj droite + D ouvre le menu RetroArch ; on s'y déplace aux flèches,
      C valide, X revient ;
- [ ] Maj droite + Entrée quitte le jeu et revient à ES.

Si un test échoue, relancer `bash scripts/diag-clavier.sh` et lire
`/dev/shm/runcommand.log` (log du dernier jeu) avant de retenter.

## 5. Retour arrière

```bash
bash scripts/restaurer-clavier.sh                                   # liste les sauvegardes
bash scripts/restaurer-clavier.sh ~/sauvegardes-clavier/<date>      # remet les fichiers
```

Un fichier qui n'existait pas avant l'installation n'est pas supprimé : il est
renommé en `<fichier>.apres-installation`.

## Reste à vérifier sur la machine

- Le modèle exact (Pi 400 ?) et ce que `lsusb` montre pour le clavier.
- **Où** la navigation échoue : ES, menu RetroArch, ou les deux.
- Le contenu actuel d'`es_input.cfg`, de `retroarch.cfg` et d'`autoconf.cfg`.
- La disposition déclarée (`/etc/default/keyboard`, attendu : `fr`) ; le clavier lui-même est AZERTY.
- La version de RetroArch et si son menu accepte Entrée / Retour arrière.
- Après installation : la liste de tests ci-dessus.
