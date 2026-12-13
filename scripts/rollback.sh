#!/usr/bin/env bash
# rollback.sh [AAAA-MM-JJ_HHMM] — repointe `current` vers une autre release.
#
#   rollback.sh                  revient à la release qui précède la cible actuelle
#   rollback.sh 2026-12-13_2212  pointe current vers cette release précise
#   rollback.sh --list           liste les releases (★ = current)
#
# Ne supprime rien : seule la cible du symlink change.
set -euo pipefail

ROOT="${ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
RELEASES="$ROOT/releases"
CURRENT="$ROOT/current"

die() { echo "rollback.sh : $*" >&2; exit 1; }

[[ -d "$RELEASES" ]] || die "aucun dossier releases/ dans $ROOT"
mapfile -t ALL < <(find "$RELEASES" -mindepth 1 -maxdepth 1 -type d -name '????-??-??_????' -printf '%f\n' | sort)
(( ${#ALL[@]} > 0 )) || die "aucune release"

CUR=""
[[ -L "$CURRENT" ]] && CUR="$(basename "$(readlink "$CURRENT")")"

if [[ "${1:-}" == "--list" || "${1:-}" == "-l" ]]; then
  for r in "${ALL[@]}"; do
    note="$(sed -n 2p "$RELEASES/$r/RELEASE_NOTE" 2>/dev/null || true)"
    [[ "$r" == "$CUR" ]] && mark="★" || mark=" "
    printf '%s %s  %s\n' "$mark" "$r" "$note"
  done
  exit 0
fi

if [[ -n "${1:-}" ]]; then
  TARGET="$1"
  [[ -d "$RELEASES/$TARGET" ]] || die "release introuvable : $TARGET (voir rollback.sh --list)"
else
  [[ -n "$CUR" ]] || die "current n'existe pas : préciser la release voulue"
  TARGET=""
  for r in "${ALL[@]}"; do
    [[ "$r" == "$CUR" ]] && break
    TARGET="$r"
  done
  [[ -n "$TARGET" ]] || die "$CUR est déjà la plus ancienne release disponible"
fi

[[ "$TARGET" != "$CUR" ]] || { echo "ℹ️  current pointe déjà sur $TARGET"; exit 0; }

ln -sfn "releases/$TARGET" "$CURRENT.new"
mv -Tf "$CURRENT.new" "$CURRENT"
echo "⏪ current : ${CUR:-(aucune)} → $TARGET"
