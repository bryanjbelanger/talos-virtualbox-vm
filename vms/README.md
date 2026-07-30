# vms/

Output directory for built Talos VirtualBox images (`.ova`).

**Nothing in here is committed** — every `*.ova` is a large binary blob that is
rebuilt on demand. Only this README is tracked (see the repo `.gitignore`), so
the directory always exists for a build to drop its output into.

## How images get here

- **CI (the real path):** `.github/workflows/build-talos-ova.yml` polls
  `siderolabs/talos` for new releases and, on the local k8s ARC runners, builds
  an importable OVA per Talos version. Each build is uploaded as a workflow
  artifact named `talos-<version>-amd64-ova`; download it and drop it here.
- **Locally:** run the build yourself and it lands here directly:

  ```bash
  ./scripts/build-talos-ova.sh v1.10.6
  ```

  (needs `qemu-img`, `xz`, `curl`, `tar`, and `python3` on PATH)

## Using an image

Import into VirtualBox:

```bash
VBoxManage import vms/talos-v1.10.6-amd64.ova
```

or **File → Import Appliance…** in the VirtualBox GUI. The appliance boots
Talos in maintenance mode; apply your machine config with `talosctl` from there.
