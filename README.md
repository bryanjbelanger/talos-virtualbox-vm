# Talos VirtualBox VM

Continuous delivery of importable **VirtualBox OVA** appliances for
[Talos Linux](https://www.talos.dev/), built on a self-hosted macOS runner.

## What it does

[`.github/workflows/build-talos-ova.yml`](.github/workflows/build-talos-ova.yml)
polls `siderolabs/talos` daily. When a Talos release appears that we have not
built yet, it runs on the self-hosted **macOS** runner (where VirtualBox lives)
and:

1. downloads the stock bare-metal raw image for that version from the Talos
   Image Factory,
2. imports it as a VDI, wraps it in a throwaway VM, and lets `VBoxManage export`
   produce a real OVA ([`scripts/build-talos-ova.sh`](scripts/build-talos-ova.sh)),
3. drops the `.ova` into [`vms/`](vms/) (gitignored) — on the runner Mac this is
   literally this working copy — and uploads it as a workflow artifact,
4. tags the repo `talos-vbox/<version>` so the next poll skips it.

Manual runs: **Actions → Build Talos OVA → Run workflow**, optionally pinning a
`version` or setting `force=true` to rebuild.

## Using an image

```bash
VBoxManage import vms/talos-v1.10.6-amd64.ova
```

or **File → Import Appliance…** in the VirtualBox GUI.

## Build one locally

```bash
./scripts/build-talos-ova.sh v1.10.6
```

Needs `curl`, `xz`, and `VBoxManage` (the VirtualBox app) on PATH.

## Setup notes

- The build runs on a **self-hosted runner** registered to this repo, on a Mac
  with VirtualBox installed. The workflow targets `runs-on: [self-hosted, macOS]`;
  adjust the labels if your runner uses a custom label.
- VirtualBox (for `VBoxManage`) and `xz` must be present on the runner host.
  VirtualBox exporting an OVA needs no nested virtualization — it never boots the
  VM — so a plain Intel Mac works.
- "For now" the OVA is delivered as a workflow artifact **and** left in `vms/` on
  the runner. The upload step is the seam to swap for a real deploy (object
  store, OCI registry, or GitHub Release asset) later.

## Why not the k8s cluster / Packer

The build was originally aimed at the k8s ARC runners, but producing a genuine
VirtualBox OVA needs the real `VBoxManage` toolchain, which the ARC pods cannot
provide (no VirtualBox, no nested virtualization). Hence the self-hosted Mac.

Packer is a poor fit for the same reason: its VirtualBox builders need VirtualBox
+ nested virt on the build host, and Talos is immutable and API-driven, so there
is no installer for Packer's provisioners to drive. Talos already ships the
finished disk image, so the "build" is just a repackage into OVA — which
`VBoxManage export` does directly.
