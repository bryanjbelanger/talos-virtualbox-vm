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
3. publishes the `.ova` as a **GitHub Release** asset — a permanent, public,
   stable download URL — and leaves a copy in [`vms/`](vms/) on the runner,
4. the Release's `<version>` tag makes the next poll skip that version.

Manual runs: **Actions → Build Talos OVA → Run workflow**, optionally pinning a
`version` or setting `force=true` to rebuild.

## Download a prebuilt image

Grab any version from the [Releases page](https://github.com/bryanjbelanger/talos-virtualbox-vm/releases).
The download URL is stable, e.g.:

```
https://github.com/bryanjbelanger/talos-virtualbox-vm/releases/download/v1.13.7/talos-v1.13.7-amd64.ova
```

Then import:

```bash
VBoxManage import talos-v1.13.7-amd64.ova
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
- Each build is published as a **GitHub Release** asset (permanent, public,
  stable URL) and also left in `vms/` on the runner. Idempotency is the Release's
  `<version>` tag: once a version is released, the daily poll skips it.

## Why not the k8s cluster / Packer

The build was originally aimed at the k8s ARC runners, but producing a genuine
VirtualBox OVA needs the real `VBoxManage` toolchain, which the ARC pods cannot
provide (no VirtualBox, no nested virtualization). Hence the self-hosted Mac.

Packer is a poor fit for the same reason: its VirtualBox builders need VirtualBox
+ nested virt on the build host, and Talos is immutable and API-driven, so there
is no installer for Packer's provisioners to drive. Talos already ships the
finished disk image, so the "build" is just a repackage into OVA — which
`VBoxManage export` does directly.
