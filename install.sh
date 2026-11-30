#!/bin/sh
# Downloads the latest self-hosted Localaze and starts its installer (LZ-100):
#
#   curl -fsSL https://github.com/localaze/self-hosted/releases/latest/download/install.sh | sh
#
# Unpacks into LOCALAZE_DIR (default /opt/localaze, or ~/localaze when that is
# not writable) after checking the package against the release's checksums,
# then runs ./localaze install, which asks a few questions. Set
# LOCALAZE_VERSION=X.Y.Z for a particular version. Nothing here needs root
# except, perhaps, creating /opt/localaze.
set -eu

RELEASES="${LOCALAZE_RELEASES:-https://github.com/localaze/self-hosted/releases}"
VERSION="${LOCALAZE_VERSION:-}"
DIR="${LOCALAZE_DIR:-/opt/localaze}"

say() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

command -v curl >/dev/null || die "curl is needed"
command -v tar >/dev/null || die "tar is needed"

if [ -z "$VERSION" ]; then
  base="$RELEASES/latest/download"
  name="localaze.tar.gz"
else
  base="$RELEASES/download/v$VERSION"
  name="localaze-$VERSION.tar.gz"
fi

if [ -e "$DIR/.env" ]; then
  die "Localaze is already installed in $DIR: run $DIR/localaze upgrade"
fi
if ! mkdir -p "$DIR" 2>/dev/null || [ ! -w "$DIR" ]; then
  if [ -z "${LOCALAZE_DIR:-}" ]; then DIR="$HOME/localaze"; mkdir -p "$DIR"; else die "cannot write to $DIR"; fi
fi

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
say "Downloading Localaze ${VERSION:-latest}..."
curl -fsSL -o "$tmp/$name" "$base/$name" || die "could not download $base/$name"
curl -fsSL -o "$tmp/SHA256SUMS" "$base/SHA256SUMS" || die "could not download the checksums"
want=$(grep " $name\$" "$tmp/SHA256SUMS" | cut -d' ' -f1)
if command -v sha256sum >/dev/null; then got=$(sha256sum "$tmp/$name" | cut -d' ' -f1); else got=$(shasum -a 256 "$tmp/$name" | cut -d' ' -f1); fi
[ -n "$want" ] && [ "$want" = "$got" ] || die "the download does not match its checksum"

tar -xzf "$tmp/$name" -C "$tmp"
src=$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -1)
cp -R "$src"/. "$DIR"/
chmod +x "$DIR/localaze"
say "Unpacked Localaze $(cat "$DIR/VERSION") into $DIR"
say ""
exec "$DIR/localaze" install "$@"
