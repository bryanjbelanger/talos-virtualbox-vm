# Talos VirtualBox VM

Continuous delivery of importable **VirtualBox OVA** appliances for
[Talos Linux](https://www.talos.dev/), built on our local k8s cluster.

## What it does

[`.github/workflows/build-talos-ova.yml`](.github/workflows/build-talos-ova.yml)
polls `siderolabs/talos` daily. When a Talos release appears that we have not
built yet, it runs on the `arc-runner-set` runners (the ARC scale set on our k8s
cluster) and:

1. downloads the stock bare-metal raw image for that version from the Talos
   Image Factory,
2. converts it to a stream-optimized VMDK and wraps it in an OVF
   ([`scripts/build-talos-ova.sh`](scripts/build-talos-ova.sh)),
3. drops the `.ova` into [`vms/`](vms/) (gitignored) and uploads it as a
   workflow artifact,
4. tags the repo `talos-vbox/<version>` so the next poll skips it.

Manual runs: **Actions → Build Talos OVA → Run workflow**, optionally pinning a
`version` or setting `force=true` to rebuild.

## Using an image

```bash
VBoxManage import vms/talos-v1.10.6-amd64.ova
```

## Build one locally

```bash
./scripts/build-talos-ova.sh v1.10.6
```

Needs `curl`, `xz`, `qemu-img`, `tar`, and `python3` on PATH.

## Setup notes

- This directory is not yet a git repo / GitHub repo. `git init`, push to
  GitHub, and enable Actions before the workflow can run.
- The `arc-runner-set` runner scale set must be registered to that repo (or its
  org), as it is for the other workflows in this org.
- "For now" the OVA is delivered as a workflow artifact. The upload step is the
  seam to swap for a real deploy (object store, OCI registry, or Release asset).

## Why not Packer

Packer's VirtualBox builders need VirtualBox + nested virtualization on the
build host — neither is available in an ARC pod. Talos is also immutable and
API-driven, so there is no installer for Packer's provisioners to drive. Since
Talos already ships the finished disk image, the "build" is just a format
repackage (raw → VMDK → OVA), which `qemu-img` does in a plain pod with no
special privileges. A Packer wrapper would add config surface without a matching
builder.
