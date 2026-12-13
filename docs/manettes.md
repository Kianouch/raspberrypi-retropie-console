# 🎮 Manettes préconfigurées

But : brancher une manette classique et pouvoir jouer tout de suite, sans passer par
« Configure Input », sans toucher aux sticks arcade déjà réglés sur la carte.

## En bref

En SSH sur le Pi, utilisateur `pi`, EmulationStation quitté (Start > Quit > Quit EmulationStation) :

```bash
bash scripts/installer-manettes.sh              # simulation : montre ce qui serait ajouté et ce qui est gardé
bash scripts/installer-manettes.sh --appliquer  # ajoute, avec sauvegarde
sudo reboot
```

Puis, manette branchée : `bash scripts/identifier-manette.sh` dit quel profil la prend.

Retour arrière : `bash scripts/restaurer-manettes.sh ~/sauvegardes-manettes/<date>`
(`es_input.cfg` remis tel quel, profils ajoutés déplacés dans `<date>/retires/`, rien n'est supprimé).

## Ce qui est installé

Deux choses par manette, comme quand on la configure dans EmulationStation :

| Pour | Fichier | Où sur le Pi |
|---|---|---|
| RetroArch (les jeux) | `config/manettes/retroarch/<nom>.cfg` | dossier d'autoconfig : `configs/all/retroarch-joypads/` ou `configs/all/retroarch/autoconfig/` |
| EmulationStation (les menus) | `config/manettes/es_input-manettes.xml` | blocs ajoutés à `~/.emulationstation/es_input.cfg` |

Chaque profil RetroArch reçoit les raccourcis RetroPie habituels : **Select = hotkey**,
Select+Start quitte le jeu, Select+X ouvre le menu RetroArch, Select+B reset,
Select+L/R charge/sauve l'état, Select+gauche/droite change d'emplacement.

Boutons : convention RetroPie, **par position façon Super Nintendo** (A = bouton de droite,
B = bas, X = haut, Y = gauche), quelle que soit l'étiquette imprimée sur la manette.

## Manettes couvertes (53 profils)

| Famille | Modèles |
|---|---|
| Xbox | 360 filaire, récepteur sans fil 360, One (2013, 2015, S), One S Bluetooth, Series X/S filaire, clones XInput « Generic X-Box pad » |
| PlayStation | DualShock 3 USB et clones (SHANWAN, Gasia), DualShock 4 v1/v2 USB et Bluetooth, adaptateur sans fil DS4, DualSense USB et Bluetooth ⚠️ |
| Switch | Pro Controller (Bluetooth, USB) ⚠️, manette SNES Switch Online, PowerA filaires, HORIPAD S |
| 8BitDo | SN30/SF30 (Pro, Pro+, Pro 2, 2.4G, Bluetooth), M30, Lite 2, Zero 2, Ultimate (filaire, C, 2C) |
| SNES USB génériques | DragonRise 0079:0011 (« USB Gamepad »), 081f:e401, iNNEXT, Twin USB Joystick |

⚠️ = écrit d'après la base SDL_GameControllerDB pour le noyau 5.10 de Raspbian buster (pilotes
génériques, sans `hid-playstation` ni `hid-nintendo`), pas encore essayé sur la console.

En mode XInput (bouton ou position « X » / « PC »), la plupart des manettes, 8BitDo comprises,
se présentent comme une manette Xbox et prennent le profil Xbox.

## Priorité aux sticks arcade

L'installateur **ajoute seulement**. Un profil du dépôt est laissé de côté (ligne `=` dans la
simulation) si, sur la carte :

- un fichier du même nom existe déjà ;
- un profil existant porte le même nom de manette ;
- un profil existant vise les mêmes identifiants USB (vendor:product).

Côté EmulationStation, un bloc n'est ajouté que si aucun bloc n'a déjà ce nom ou ce GUID.
En plus, le générateur refuse tout profil visant un encodeur arcade connu (DragonRise 0079:0006,
Xin-Mo, Ultimarc, HuiJia).

Conséquence voulue : une manette SNES USB qui a le même nom noyau qu'un stick arcade
(cas fréquent avec les puces DragonRise) ne reçoit pas de profil ; il suffit de la configurer
une fois dans EmulationStation.

## Comment la bonne config est choisie

- **RetroArch** compare chaque profil à la manette branchée : mêmes identifiants USB = 3 points,
  même nom = 2 points ; le meilleur score gagne. Un profil sert donc aussi aux clones qui
  reprennent les identifiants d'origine.
- **EmulationStation** cherche le GUID SDL exact, puis le **nom** de la manette. Les GUID livrés
  ont une version à 0 (inconnue d'avance) : c'est le nom qui fait le lien. SDL 2.0.10 de
  RetroPie sous buster reprend le nom du noyau, le même que RetroArch.

Si une manette n'est pas reconnue : la configurer une fois dans EmulationStation
(Start > Configure Input). RetroPie écrit alors son propre profil et met le nôtre de côté en `.bak`.

## Manettes SNES sans fil miadore (attendues jeudi)

Modèle : « miadore 2 PCS Manette SNES sans fil », récepteur USB 2,4 GHz, compatible Switch/PC.
Ses identifiants ne sont pas publiés. Ces récepteurs se présentent en général comme l'un de :

| Se présente comme | Profil qui la prendra |
|---|---|
| manette XInput (`Generic X-Box pad`, `Microsoft X-Box 360 pad`, 045e:028e) | Xbox |
| Pro Controller Switch (057e:2009) | Switch Pro, pilote générique ⚠️ |
| manette DInput DragonRise (0079:0011, `USB Gamepad `) | SNES USB générique |
| `Twin USB Joystick` (0810:0001) | SNES USB générique |

À la réception : brancher le récepteur, lancer `bash scripts/identifier-manette.sh` et garder
la sortie. Si elle dit « AUCUN » ou « INCONNUE », la configurer une fois dans EmulationStation
(30 secondes), ou envoyer la sortie pour qu'un profil exact soit ajouté au dépôt.

## Régénérer les profils

Les fichiers de `config/manettes/` sont produits par `scripts/generer-manettes.py` (sur un PC,
pas sur le Pi) à partir d'une sélection des profils udev de
[libretro/retroarch-joypad-autoconfig](https://github.com/libretro/retroarch-joypad-autoconfig)
(licence MIT, commit `e1efd36`) et de quelques profils écrits ici :

```bash
git clone https://github.com/libretro/retroarch-joypad-autoconfig /tmp/rjac
git -C /tmp/rjac checkout e1efd36239320dd41c4d6834df2479411bea1f66
python3 scripts/generer-manettes.py /tmp/rjac/udev
```

Pour ajouter une manette : une ligne dans `SELECTION` du script (fichier libretro, ou profil
décrit à la main avec le nom et les identifiants donnés par `identifier-manette.sh`), puis relancer.

## Ce qui reste à vérifier sur la console

- Simulation puis installation sur la vraie carte ; lire la liste des profils gardés.
- Une manette Xbox ou PS4 : menus ES, un jeu, Select+Start.
- Les manettes miadore : `identifier-manette.sh`, puis menus et jeu.
