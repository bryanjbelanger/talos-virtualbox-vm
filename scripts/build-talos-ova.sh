#!/usr/bin/env bash
#
# Build an importable VirtualBox OVA from a Talos Linux release.
#
# Talos does not ship a VirtualBox appliance, so we take the bare-metal raw disk
# image from the Image Factory, convert it to a stream-optimized VMDK (the disk
# format an OVA carries), wrap it in a generic OVF descriptor, and tar the two
# together. The result imports with `VBoxManage import` or the GUI's Import
# Appliance dialog.
#
# Usage:
#   scripts/build-talos-ova.sh <version> [schematic-id] [output-dir]
#
#   version       Talos release tag, e.g. v1.10.6
#   schematic-id  Image Factory schematic (default: the empty/stock schematic)
#   output-dir    where the .ova lands (default: vms)
#
# Requires: curl, xz, qemu-img, tar, python3
set -euo pipefail

VERSION="${1:?usage: build-talos-ova.sh <version> [schematic-id] [output-dir]}"
# Stock schematic (no system extensions / no extra kernel args). This is the
# well-known default id published by the Image Factory; override for custom
# images. See https://www.talos.dev/latest/learn-more/image-factory/
SCHEMATIC="${2:-376567988ad370138ad8b2698212367b8edcb69b5fd68c80be1f2ec7d603b4ba}"
OUTDIR="${3:-vms}"
ARCH="amd64"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/talos.ovf.template"
NAME="talos-${VERSION}-${ARCH}"
URL="https://factory.talos.dev/image/${SCHEMATIC}/${VERSION}/metal-${ARCH}.raw.xz"

for tool in curl xz qemu-img tar python3; do
  command -v "$tool" >/dev/null 2>&1 || { echo "::error::missing required tool: $tool" >&2; exit 1; }
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo ">> Downloading Talos ${VERSION} raw disk image"
echo "   $URL"
curl -fSL --retry 3 --retry-delay 5 -o "$WORK/metal.raw.xz" "$URL"

echo ">> Decompressing"
xz -d "$WORK/metal.raw.xz"   # -> $WORK/metal.raw

echo ">> Converting raw -> stream-optimized VMDK"
qemu-img convert -f raw -O vmdk -o subformat=streamOptimized \
  "$WORK/metal.raw" "$WORK/${NAME}.vmdk"

# OVF needs the disk's virtual (uncompressed) capacity and the on-disk size of
# the packaged VMDK, both in bytes.
CAPACITY="$(qemu-img info --output=json "$WORK/metal.raw" \
  | python3 -c 'import sys,json; print(json.load(sys.stdin)["virtual-size"])')"
FILESIZE="$(stat -c %s "$WORK/${NAME}.vmdk" 2>/dev/null || stat -f %z "$WORK/${NAME}.vmdk")"

echo ">> Rendering OVF descriptor (capacity=${CAPACITY}B, disk=${FILESIZE}B)"
sed -e "s|DISK_HREF|${NAME}.vmdk|g" \
    -e "s|FILE_SIZE|${FILESIZE}|g" \
    -e "s|DISK_CAPACITY|${CAPACITY}|g" \
    -e "s|VM_NAME|${NAME}|g" \
    "$TEMPLATE" > "$WORK/${NAME}.ovf"

echo ">> Packaging OVA"
# The .ovf MUST be the first entry in the tar; the disk follows. `tar` keeps the
# order given on the command line.
( cd "$WORK" && tar -cf "${NAME}.ova" "${NAME}.ovf" "${NAME}.vmdk" )

mkdir -p "$OUTDIR"
mv "$WORK/${NAME}.ova" "$OUTDIR/${NAME}.ova"

echo ">> Done: ${OUTDIR}/${NAME}.ova"
