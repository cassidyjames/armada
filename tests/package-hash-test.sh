#!/usr/bin/env bash
# A package's hash changes only with the Containerfile stages and files it builds from.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGES="$ROOT/packages"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

fail() {
    echo "package-hash: $*" >&2
    exit 1
}

for dir in "$PACKAGES"/*/; do
    pkg="$(basename "$dir")"
    [[ -f "$dir/build.sh" && ! -f "$dir/RELEASE.env" ]] || continue
    hash="$("$PACKAGES/package-hash.sh" "$pkg")" || fail "$pkg has no hash"
    [[ "$hash" =~ ^[0-9a-f]{32}$ ]] || fail "$pkg hash is malformed: $hash"
done

work="$tmp/packages"
mkdir "$work"
cp -a "$PACKAGES"/{Containerfile,package-hash.sh,package-stages.awk,toolchain.env,scrub-scratch.sh} "$work/"
cp -a "$PACKAGES"/{armada-rgb,armada-logos,fex,gamescope,gamescope-session,kwin,mesa,mesa-x86} "$work/"

watched=(armada-rgb armada-logos fex gamescope-session mesa-x86)
declare -A before

snapshot() {
    local pkg
    for pkg in "${watched[@]}"; do
        before[$pkg]="$("$work/package-hash.sh" "$pkg")"
    done
}

expect() {
    local change=$1 label=$2 pkg now
    shift 2
    for pkg in "$@"; do
        now="$("$work/package-hash.sh" "$pkg")"
        if [[ "$change" == changed && "$now" == "${before[$pkg]}" ]]; then
            fail "$label: $pkg hash should change"
        elif [[ "$change" == same && "$now" != "${before[$pkg]}" ]]; then
            fail "$label: $pkg hash should not change"
        fi
    done
}

snapshot
printf '\n# a comment\n\n' >> "$work/Containerfile"
sed -i 's|^FROM scratch AS out-armada-rgb$|# note\n&|' "$work/Containerfile"
expect same "comments and blank lines" "${watched[@]}"

snapshot
sed -i '/^FROM builder-base AS pkg-kwin$/,/^COPY --from=pkg-kwin /d' "$work/Containerfile"
expect same "removing another package's stages" "${watched[@]}"

snapshot
sed -i 's|^COPY armada-logos/ /work/$|&\nRUN true|' "$work/Containerfile"
expect changed "editing own stage" armada-logos
expect same "editing another package's stage" armada-rgb fex gamescope-session mesa-x86

snapshot
sed -i 's|^COPY toolchain.env scrub-scratch.sh /src/$|&\nRUN true|' "$work/Containerfile"
expect changed "editing builder-base" armada-rgb armada-logos fex gamescope-session
expect same "editing a stage it does not use" mesa-x86

snapshot
sed -i 's|^RUN ./build-sysroot.sh$|& --verbose|' "$work/Containerfile"
expect changed "editing a stage it copies from" fex
expect same "editing another package's dependency" armada-rgb gamescope-session mesa-x86

snapshot
echo "# hash input" >> "$work/mesa/BASE.env"
expect changed "editing a sibling it copies" mesa-x86
expect same "editing an unrelated sibling" armada-rgb fex gamescope-session

snapshot
echo "# hash input" >> "$work/gamescope/TERRA.env"
expect changed "editing a single copied file" gamescope-session
expect same "editing a file it does not copy" armada-rgb fex mesa-x86

snapshot
sed -i 's|^ARG GUEST_BUILDER_IMAGE$|&\nARG EXTRA_IMAGE|' "$work/Containerfile"
expect changed "editing global ARGs" "${watched[@]}"

mkdir "$work/no-stage"
touch "$work/no-stage/build.sh"
if "$work/package-hash.sh" no-stage >/dev/null 2>&1; then
    fail "a package without a stage got a hash"
fi

echo "package-hash tests passed"
