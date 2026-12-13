# Inventaire en lecture seule

`scripts/inventaire-config.sh` produit un rapport texte d'une installation RetroPie, sans rien modifier.

## Ce qui est inventorié

| # | Section | Fichiers lus |
|---|---|---|
| 1 | Réglages et thème EmulationStation | `es_settings.cfg`, thèmes dans `/etc/emulationstation/themes` et `configs/all/emulationstation/themes`, `es_systems.cfg` |
| 2 | Manettes et clavier dans ES | `es_input.cfg` (un bloc par périphérique, clavier configuré ou non) |
| 3 | RetroArch global | `configs/all/retroarch.cfg` : pilotes, hotkeys, toutes les lignes `input_*` actives |
| 4 | Profils de manettes | `retroarch-joypads/`, `retroarch/autoconfig` |
| 5 | Surcharges par système | `configs/<système>/retroarch.cfg`, remaps |
| 6 | Lancement | `emulators.cfg` (émulateur par défaut), `runcommand.cfg`, `autostart.sh` |
| 7 | Clavier système | `/etc/default/keyboard`, `console-setup`, règles udev, modprobe, noms des appareils Bluetooth |
| 8 | Boot | `config.txt` (si la partition boot est trouvée ou passée avec `-b`) |
| 9 | Jeux et médias | par système : jeux, taille, entrées de gamelist, screenshots, marquees, vidéos, extensions |

## Utilisation

En SSH sur le Pi :

```bash
./scripts/inventaire-config.sh > rapport.txt
```

Carte SD branchée sur un autre PC Linux (partition ext4 montée en lecture seule) :

```bash
sudo mkdir -p /mnt/rpi
sudo blockdev --setro /dev/sdX2          # vérifier d'abord la carte avec lsblk -b (taille + label)
sudo mount -o ro,noload /dev/sdX2 /mnt/rpi
./scripts/inventaire-config.sh -b /mnt/rpi-boot /mnt/rpi > rapport.txt   # -b est facultatif
```

Options : `-u UTILISATEUR` (défaut `pi`), `-b DOSSIER_BOOT`, `--sans-medias` (plus rapide), `--rw-ok`, `--help`.

## Garde-fous

- Le script n'écrit aucun fichier : le rapport sort sur la sortie standard, à rediriger où vous voulez
  (ailleurs que sur la carte).
- Une racine autre que `/` doit être un point de montage (`mountpoint -q`), sinon arrêt : une carte absente
  ne donne pas un rapport vide trompeur.
- Une racine montée en lecture-écriture est refusée, sauf avec `--rw-ok`.
- Le script s'arrête s'il ne trouve pas `/opt/retropie` sous la racine.
- Les valeurs des clés sensibles (`*password*`, `*token*`, `*username*`, `*nick*`…) sont remplacées par `"****"`.
  Les clés d'appairage Bluetooth ne sont jamais lues, seulement les noms des appareils.

En SSH sur un système vivant, lire des fichiers peut mettre à jour leur date d'accès (`relatime`) : c'est le seul
effet, aucune donnée n'est modifiée.

## Lire le rapport pour le problème du clavier

- Section 2 : `Clavier configuré : NON` veut dire qu'EmulationStation n'a jamais enregistré le clavier.
- Section 3 : `input_driver`, `input_joypad_driver`, `input_enable_hotkey` et les touches `input_player1_*`
  montrent si RetroArch attend le clavier et avec quelles touches.
- Section 7 : le layout (`XKBLAYOUT`) explique des touches décalées (AZERTY ou QWERTY).
