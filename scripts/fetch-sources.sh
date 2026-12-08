#!/usr/bin/env bash
set -euo pipefail

repo_root=$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
lock=$repo_root/build/source-lock.json
cache=${BRUN_SRC_DIR:-$HOME/.cache/brun}/cache

(($# == 1)) || { printf 'Usage: %s WORK_DIR\n' "$0" >&2; exit 2; }
work=$1
[[ $work == /* && $work != / ]] || {
    printf 'fetch-sources: WORK_DIR must be an absolute path other than /\n' >&2
    exit 2
}
[[ ! -e $work ]] || { printf 'fetch-sources: already exists: %s\n' "$work" >&2; exit 2; }
mkdir -p "$work" "$cache"

source_field()
{
    python3 - "$lock" "$1" "$2" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    lock = json.load(handle)
print(lock["sources"][sys.argv[2]][sys.argv[3]])
PY
}

sources=(
    libhybris=libhybris
    android_headers=android-headers-30
)

for source in "${sources[@]}"; do
    name=${source%%=*}
    dir=$work/${source#*=}
    url=$(source_field "$name" url)
    revision=$(source_field "$name" revision)
    bare=$cache/$name.git

    if [[ ! -d $bare ]]; then
        git init -q --bare "$bare"
    fi
    if git --git-dir="$bare" remote get-url origin >/dev/null 2>&1; then
        git --git-dir="$bare" remote set-url origin "$url"
    else
        git --git-dir="$bare" remote add origin "$url"
    fi
    git --git-dir="$bare" fetch -q --depth 1 origin "$revision"
    [[ $(git --git-dir="$bare" rev-parse FETCH_HEAD) == "$revision" ]] || {
        printf 'fetch-sources: revision mismatch for %s\n' "$name" >&2
        exit 3
    }

    mkdir -p "$dir"
    git --git-dir="$bare" archive "$revision" | tar -x -C "$dir"
done

libhybris=$work/libhybris
git init -q "$libhybris"
git -C "$libhybris" add -A -f
for patch in "$repo_root"/patches/libhybris/*.patch; do
    git -C "$libhybris" apply --check "$patch"
    git -C "$libhybris" apply "$patch"
done
git -C "$libhybris" diff --check
printf 'PASS sources ready in %s\n' "$work"
