#!/usr/bin/env bash
# Prints a package's content hash, used as the tag for its published artifacts.
# The prepare job and the image build both derive it here, so they resolve the
# same image.
#
# The hash only includes what actually affects the package's build: the shared
# preamble, the Containerfile stages it builds from, and the files those stages
# COPY. Editing, adding, or dropping another package leaves it unchanged, so
# untouched packages can reuse their published images.
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
pkg="${1:?usage: package-hash.sh <package>}"
[ -d "${pkg}" ] || { echo "unknown package: ${pkg}" >&2; exit 1; }

stages() {
    awk -v target="out-${pkg}" -v mode="$1" -f package-stages.awk Containerfile
}

stage_text="$(stages text)"
mapfile -t paths < <(stages sources | sed 's:/*$::' | LC_ALL=C sort -u)
paths+=("${pkg}")

# Exclusions for local builds
prune=(-not -path "*/out/*" -not -path "*/.ccache/*"
       -not -path "*/work/*" -not -path "*/target/*")

list_files() {
    for p in "${paths[@]}"; do
        if [ -d "$p" ]; then
            find "$p" -type f "${prune[@]}" -print0
        else
            printf '%s\0' "$p"
        fi
    done | LC_ALL=C sort -zu
}

list_links() {
    for p in "${paths[@]}"; do
        if [ -d "$p" ]; then
            find "$p" -type l "${prune[@]}" -printf '%p -> %l\0'
        fi
    done | LC_ALL=C sort -zu
}

# Modes and symlink targets too, so a permission or link fix rebuilds.
{
    printf '%s\n' "${stage_text}"
    list_files | xargs -0 sha256sum
    list_files | xargs -0 stat -c '%a %n'
    list_links
} | sha256sum | cut -c1-32
