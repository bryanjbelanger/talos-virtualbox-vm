#!/usr/bin/env bash
#
# Build an importable VirtualBox OVA from a Talos Linux release, using the local
# VirtualBox install (VBoxManage). Intended to run on the self-hosted macOS
# runner, where VirtualBox actually lives.
#
# Talos ships no VirtualBox appliance, so we take the bare-metal raw disk image
# from the Image Factory, import it as a VDI, wrap it in a throwaway VM, and let
# VBoxManage export a real OVA. Letting VirtualBox author the OVF/manifest is far
# more robust than hand-rolling one — the output is guaranteed importable.
#
# Usage:
#   scripts/build-talos-ova.sh <version> [schematic-id] [output-dir]
#
#   version       Talos release tag, e.g. v1.10.6
#   schematic-id  Image Factory schematic (default: the empty/stock schematic)
#   output-dir    where the .ova lands (default: vms)
#
# Requires: curl, xz, VBoxManage
set -euo pipefail

VERSION="${1:?usage: build-talos-ova.sh <version> [schematic-id] [output-dir]}"
# Stock schematic (no system extensions / no extra kernel args). This is the
# well-known default id published by the Image Factory; override for custom
# images. See https://www.talos.dev/latest/learn-more/image-factory/
SCHEMATIC="${2:-376567988ad370138ad8b2698212367b8edcb69b5fd68c80be1f2ec7d603b4ba}"
OUTDIR="${3:-vms}"
ARCH="amd64"

NAME="talos-${VERSION}-${ARCH}"
URL="https://factory.talos.dev/image/${SCHEMATIC}/${VERSION}/metal-${ARCH}.raw.xz"

for tool in curl xz VBoxManage; do
  command -v "$tool" >/dev/null 2>&1 || { echo "::error::missing required tool: $tool" >&2; exit 1; }
done

WORK="$(mktemp -d)"
# A unique VM name so overlapping or stale runs never collide in the registry.
VM="talosbuild-${VERSION}-$$"
# Point VirtualBox at a throwaway config/registry so this build never touches the
# runner user's real VMs, media registry, or default machine folder.
export VBOX_USER_HOME="$WORK/vbox"
mkdir -p "$VBOX_USER_HOME"

cleanup() {
  VBoxManage unregistervm "$VM" --delete >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

echo ">> Downloading Talos ${VERSION} raw disk image"
echo "   $URL"
curl -fSL --retry 3 --retry-delay 5 -o "$WORK/metal.raw.xz" "$URL"

echo ">> Decompressing"
xz -d "$WORK/metal.raw.xz"   # -> $WORK/metal.raw

echo ">> Importing raw disk as VDI"
VBoxManage convertfromraw "$WORK/metal.raw" "$WORK/${NAME}.vdi" --format VDI

echo ">> Creating throwaway VM ${VM}"
VBoxManage createvm --name "$VM" --ostype Linux_64 --basefolder "$VBOX_USER_HOME" --register
VBoxManage modifyvm "$VM" --memory 2048 --cpus 2 --nic1 nat --boot1 disk
VBoxManage storagectl "$VM" --name SATA --add sata --controller IntelAhci --portcount 1
VBoxManage storageattach "$VM" --storagectl SATA --port 0 --device 0 \
  --type hdd --medium "$WORK/${NAME}.vdi"

echo ">> Exporting OVA"
mkdir -p "$OUTDIR"
# VBoxManage refuses to overwrite; clear any prior build of this exact version
# (matters when the workflow is dispatched with force=true).
rm -f "$OUTDIR/${NAME}.ova"
VBoxManage export "$VM" --output "$OUTDIR/${NAME}.ova" \
  --vsys 0 --product "Talos Linux" --producturl "https://www.talos.dev/" \
  --vendor "Sidero Labs" --version "$VERSION"

echo ">> Done: ${OUTDIR}/${NAME}.ova"
