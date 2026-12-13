# Bluefin Classic Nvidia 580

A custom [bootc](https://github.com/bootc-dev/bootc) / Universal Blue OCI image built on top of **Bluefin Classic** (`ghcr.io/ublue-os/bluefin:latest`), tailored for hardware requiring the **Nvidia 580 LTS** driver branch, with **OpenZFS**, **Waydroid**, and a full **QEMU/KVM** virtualization stack pre-installed.

> Started from the Universal Blue [image-template](https://github.com/ublue-os/image-template) and heavily inspired by [serandel/bluefin-dx-slimbook](https://github.com/serandel/bluefin-dx-slimbook).

---

## Features

- **Base Image**: `ghcr.io/ublue-os/bluefin:latest` (Bluefin Classic).
- **Nvidia 580 LTS**: Installed from the [negativo17](https://negativo17.org/repos/fedora-nvidia-580.repo) `fedora-nvidia-580` repository (`nvidia-driver`, `akmod-nvidia`, `nvidia-settings`, `nvidia-driver-libs.i686`, `nvidia-driver-cuda`, `libva-nvidia-driver`), with the `nvidia-kmod` module pre-built against the exact image kernel.
- **OpenZFS**: Installed from the [official OpenZFS Fedora repository](https://zfsonlinux.org/) (`zfs`, `zfs-dkms`), with `zfs` and `spl` kernel modules pre-compiled via DKMS for the image kernel.
- **Waydroid**: `waydroid` and `waydroid-selinux` for running Android containers.
- **Virtualization (QEMU / KVM / libvirt)**: Full `qemu`, `qemu-kvm`, `qemu-user-static`, `qemu-user-binfmt`, `edk2-ovmf` / `edk2-aarch64` / `edk2-riscv64`, `swtpm`, `guestfs-tools`, `libvirt`, and `virt-manager`, with `virtqemud.socket` enabled.
- **Extra Utilities**: `git-delta`, `pass`, `cups-pdf`, and `tailscale` (updated from the official `tailscale-stable` repo).
- **Signed Images**: Container images are signed with [Cosign](https://github.com/sigstore/cosign) (public key in [`cosign.pub`](./cosign.pub)).

---

## Installation / Switching

From an existing Universal Blue or Fedora Atomic (`bootc`) system:

```bash
sudo bootc switch ghcr.io/asormanni/bluefin-nvidia-580:latest
```

Or using `rpm-ostree` with container signature verification:

```bash
rpm-ostree rebase ostree-image-signed:docker://ghcr.io/asormanni/bluefin-nvidia-580:latest
```

Reboot after the command completes to boot into the new image.

---

## Repository Structure

- [`Containerfile`](./Containerfile) — Defines the image customization: installs matching `kernel-devel`, Nvidia 580 LTS packages, virtualization & Waydroid packages, builds `nvidia-kmod` via `akmodsbuild` and OpenZFS modules via `dkms`, cleans up build-time dependencies, and brands `/usr/lib/os-release`.
- [`image-template.env`](./image-template.env) — Image metadata and build parameters (`IMAGE_NAME`, `REPO_ORGANIZATION`, `DEFAULT_TAG`, `BIB_IMAGE`).
- [`Justfile`](./Justfile) — Local build, rechunking, and VM/ISO image generation recipes (`just build`, `just rechunk`, `just build-qcow2`, etc.).
- [`.github/workflows/build.yml`](./.github/workflows/build.yml) — Builds, signs, and pushes `ghcr.io/asormanni/bluefin-nvidia-580:latest` on pushes to `main`, pull requests, manual dispatch, and weekly on Wednesdays at 00:00 UTC.
- [`.github/workflows/build-disk.yml`](./.github/workflows/build-disk.yml) — Generates bootable disk images (ISO, QCOW2, raw) via `bootc-image-builder`.
- [`.github/workflows/cleanup.yml`](./.github/workflows/cleanup.yml) — Cleans up old container image versions on GHCR.
- [`cosign.pub`](./cosign.pub) — Public key used to verify image signatures.

---

## Building Locally

You can build the container image locally using `just` (available by default on Universal Blue images) or `podman`:

```bash
# Using Justfile
just build

# Or directly with Podman
podman build --no-cache --rm --pull -t bluefin-nvidia-580:latest .
```

To test a locally built image with `bootc` (built as root so it is available in root's container storage):

```bash
sudo just build
sudo bootc switch --transport containers-storage localhost/bluefin-nvidia-580:latest
```

For disk image builds (QCOW2, ISO, raw), see the recipes in [`Justfile`](./Justfile) (e.g. `just build-qcow2`).
