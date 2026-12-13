#!/usr/bin/env bash
# release.sh "note" — fige le dossier de travail dans une release datée.
#
#   releases/AAAA-MM-JJ_HHMM/   copie en lecture seule (liens physiques vers la précédente)
#   current -> releases/…       symlink vers la release active
#
# Élagage : on garde les KEEP dernières releases (3 par défaut). Les plus
# anciennes partent dans archive/releases/ (rien n'est supprimé), et la cible
# de `current` n'est jamais touchée.
#
# Variables : ROOT (racine du projet), SRC (dossier à figer, défaut $ROOT/work),
#             KEEP (défaut 3), TZ_RELEASE (défaut Europe/Paris).
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SRC="${SRC:-$ROOT/work}"
KEEP="${KEEP:-3}"
TZ_RELEASE="${TZ_RELEASE:-Europe/Paris}"
RELEASES="$ROOT/releases"
ARCHIVE="$ROOT/archive/releases"
CURRENT="$ROOT/current"

die() { echo "release.sh : $*" >&2; exit 1; }

[[ $# -ge 1 && -n "$1" ]] || die 'usage : release.sh "note décrivant la release"'
NOTE="$*"
[[ "$KEEP" =~ ^[1-9][0-9]*$ ]] || die "KEEP doit être un entier >= 1 (reçu : $KEEP)"
command -v rsync >/dev/null || die "rsync est introuvable"

# Garde-fous : la source doit exister et ne pas être vide.
[[ -d "$SRC" ]] || die "dossier source absent : $SRC"
[[ -n "$(ls -A "$SRC")" ]] || die "dossier source vide : $SRC (rien à figer)"

mkdir -p "$RELEASES"
STAMP="$(TZ="$TZ_RELEASE" date +%Y-%m-%d_%H%M)"
HUMAN="$(TZ="$TZ_RELEASE" date '+%Y-%m-%d - %H:%M')"
DEST="$RELEASES/$STAMP"
[[ ! -e "$DEST" ]] || die "la release $STAMP existe déjà (attendre la minute suivante)"

# Release précédente = la plus récente (les noms se trient chronologiquement).
PREV="$(find "$RELEASES" -mindepth 1 -maxdepth 1 -type d -name '????-??-??_????' | sort | tail -n 1)"

TMP="$RELEASES/.tmp-$STAMP"
trap 'if [[ -d "$TMP" ]]; then chmod -R u+w "$TMP"; rm -rf "$TMP"; fi' EXIT

LINK_DEST=()
[[ -n "$PREV" ]] && LINK_DEST=(--link-dest="$PREV")
# --chmod=a-w : mêmes droits que la release précédente, sinon pas de lien physique.
rsync -a --delete --chmod=a-w "${LINK_DEST[@]}" "$SRC"/ "$TMP"/

printf '%s\n%s\n' "$HUMAN" "$NOTE" > "$TMP/RELEASE_NOTE"
chmod -R a-w "$TMP"
chmod u+w "$TMP"            # le temps du renommage
mv -T "$TMP" "$DEST"
chmod a-w "$DEST"

# Bascule atomique du symlink current.
ln -sfn "releases/$STAMP" "$CURRENT.new"
mv -Tf "$CURRENT.new" "$CURRENT"
echo "✅ release $STAMP  →  current  ($NOTE)"

# Élagage : tout ce qui dépasse KEEP part dans archive/, sauf la cible de current.
CUR_TARGET="$(basename "$(readlink -f "$CURRENT")")"
mapfile -t ALL < <(find "$RELEASES" -mindepth 1 -maxdepth 1 -type d -name '????-??-??_????' -printf '%f\n' | sort)
EXCESS=$(( ${#ALL[@]} - KEEP ))
if (( EXCESS > 0 )); then
  mkdir -p "$ARCHIVE"
  for r in "${ALL[@]:0:EXCESS}"; do
    if [[ "$r" == "$CUR_TARGET" ]]; then
      echo "⏭️  $r est la cible de current : conservée"
      continue
    fi
    chmod u+w "$RELEASES/$r"   # nécessaire pour changer de dossier parent
    mv -T "$RELEASES/$r" "$ARCHIVE/$r"
    chmod a-w "$ARCHIVE/$r"
    echo "📦 $r déplacée dans archive/releases/"
  done
fi

# Commit git local, si le projet est un dépôt git.
if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git -C "$ROOT" add -A
  if git -C "$ROOT" diff --cached --quiet; then
    echo "ℹ️  git : rien de nouveau à committer"
  else
    git -C "$ROOT" commit -q -m "release $STAMP : $NOTE" && echo "📝 commit git : release $STAMP"
  fi
fi
