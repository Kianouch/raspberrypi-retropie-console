# raspberrypi-retropie-console

Outils pour remettre au propre une console rétro Raspberry Pi sous RetroPie.

| | Outil | Rôle |
|---|---|---|
| 🔍 | [`scripts/inventaire-config.sh`](scripts/inventaire-config.sh) | Inventaire en lecture seule : thème ES, manettes et clavier, RetroArch, jeux et médias par système ([doc](docs/inventaire.md)) |

```bash
./scripts/inventaire-config.sh > rapport.txt            # en SSH sur le Pi
./scripts/inventaire-config.sh /mnt/rpi > rapport.txt   # carte SD montée en ro,noload
```

Licence MIT.
