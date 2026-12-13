# 📦 Releases et retour arrière

## Principe

```
work/                         ← dossier de travail (ce qu'on modifie)
releases/
├── 2026-12-13_2140/          ← releases figées, en lecture seule
├── 2026-12-13_2212/
└── 2026-12-14_0915/
current -> releases/2026-12-14_0915
archive/releases/             ← releases sorties de l'élagage (rien n'est supprimé)
```

`releases/`, `current` et `archive/` restent **locaux** : ils sont exclus par le `.gitignore`.

## `scripts/release.sh "note"`

1. Vérifie que `work/` existe et n'est pas vide.
2. Copie `work/` dans `releases/AAAA-MM-JJ_HHMM/` (heure de Paris) avec `rsync --link-dest` : un fichier
   identique à la release précédente devient un **lien physique**, donc une vieille release ne coûte
   presque rien en place.
3. Ajoute `RELEASE_NOTE` (date - heure + note) et passe tout en lecture seule.
4. Bascule `current` de façon atomique vers la nouvelle release.
5. Élagage : au-delà de `KEEP` releases (3 par défaut), les plus anciennes partent dans
   `archive/releases/`. La cible de `current` n'est **jamais** déplacée.
6. Si le projet est un dépôt git, fait un commit `release AAAA-MM-JJ_HHMM : note`.

Variables utiles :

| Variable | Défaut | Rôle |
|---|---|---|
| `ROOT` | dossier parent de `scripts/` | racine du projet |
| `SRC` | `$ROOT/work` | dossier à figer |
| `KEEP` | `3` | nombre de releases gardées dans `releases/` |
| `TZ_RELEASE` | `Europe/Paris` | fuseau du nom de release |

Deux releases dans la même minute : la seconde est refusée (attendre la minute suivante).

## `scripts/rollback.sh`

```bash
scripts/rollback.sh --list            # ★ = release active
scripts/rollback.sh                   # revient à la release précédente
scripts/rollback.sh 2026-12-13_2212   # pointe current vers cette release
```

Seul le symlink `current` change : aucune release n'est modifiée ni supprimée.

## Gros fichiers

Git ne sait pas ignorer un fichier selon sa taille. Le hook `scripts/pre-commit` refuse tout fichier
ajouté de plus de 5 Mo (`MAX_MB` pour changer le seuil) :

```bash
ln -s ../../scripts/pre-commit .git/hooks/pre-commit
```
