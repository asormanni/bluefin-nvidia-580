# Bluefin Classic Nvidia 580

A custom [bootc](https://github.com/bootc-dev/bootc) / Universal Blue OCI image family built on top of **Bluefin Classic** (`ghcr.io/ublue-os/bluefin:latest` and `ghcr.io/ublue-os/bluefin-dx:latest`), tailored for hardware requiring the **Nvidia 580 LTS** driver branch, with **OpenZFS** pre-installed (and **Incus Web UI** on the DX variant).

> Started from the Universal Blue [image-template](https://github.com/ublue-os/image-template) and heavily inspired by [serandel/bluefin-dx-slimbook](https://github.com/serandel/bluefin-dx-slimbook).

---

## Variants

| Image | Base Image | Description |
| --- | --- | --- |
| `gitea.asormanni.org/andrea/bluefin-nvidia-580:latest` | `ghcr.io/ublue-os/bluefin:latest` | Standard Bluefin Classic with Nvidia 580 LTS and OpenZFS |
| `gitea.asormanni.org/andrea/bluefin-dx-nvidia-580:latest` | `ghcr.io/ublue-os/bluefin-dx:latest` | Developer Experience (DX) Bluefin Classic with Nvidia 580 LTS, OpenZFS, and Incus Web UI (keeps all upstream DX tools) |

> **Primary repository & registry**: builds run locally on a self-hosted rootless `act_runner` and are published to the Gitea Container Registry (`gitea.asormanni.org/andrea/...`). GitHub is kept as a push mirror with `.github/` preserved.

---

## Features

- **Base Images**: `ghcr.io/ublue-os/bluefin:latest` and `ghcr.io/ublue-os/bluefin-dx:latest` (Bluefin Classic), preserving each base image's native feature set.
- **Nvidia 580 LTS**: Installed from the [negativo17](https://negativo17.org/repos/fedora-nvidia-580.repo) `fedora-nvidia-580` repository (`nvidia-driver`, `akmod-nvidia`, `nvidia-settings`, `nvidia-driver-libs.i686`, `nvidia-driver-cuda`, `libva-nvidia-driver`), with the `nvidia-kmod` module pre-built against the exact image kernel.
- **OpenZFS**: Installed from the [official OpenZFS Fedora repository](https://zfsonlinux.org/) (`zfs`, `zfs-dkms`), with `zfs` and `spl` kernel modules pre-compiled via DKMS for the image kernel.
- **Incus Web UI (DX variant)**: Automatically installs `incus-ui-canonical` into `/usr/share/incus-ui` and configures `INCUS_UI` for `incus.service` when `incusd` is present (i.e. on `bluefin-dx`).
- **Extra Utilities**: `git-delta`, `pass`, `cups-pdf`, and `tailscale` (updated from the official `tailscale-stable` repo).
- **Signed Images**: Container images are signed with [Cosign](https://github.com/sigstore/cosign) (public key in [`cosign.pub`](./cosign.pub)).

---

## Installation / Switching

From an existing Universal Blue or Fedora Atomic (`bootc`) system, switch to the variant you prefer:

```bash
# Standard variant
sudo bootc switch gitea.asormanni.org/andrea/bluefin-nvidia-580:latest

# Developer Experience (DX) variant
sudo bootc switch gitea.asormanni.org/andrea/bluefin-dx-nvidia-580:latest
```

Or using `rpm-ostree` with container signature verification:

```bash
# Standard variant
rpm-ostree rebase ostree-image-signed:docker://gitea.asormanni.org/andrea/bluefin-nvidia-580:latest

# Developer Experience (DX) variant
rpm-ostree rebase ostree-image-signed:docker://gitea.asormanni.org/andrea/bluefin-dx-nvidia-580:latest
```

Reboot after the command completes to boot into the new image.

---

## Post-Installation

### OpenZFS

Verify that the ZFS kernel module is loaded:

```bash
sudo modprobe zfs
zpool status
```

To load the `zfs` module automatically at boot:

```bash
echo "zfs" | sudo tee /etc/modules-load.d/zfs.conf
```

### Incus & Web UI (DX variant)

On `bluefin-dx-nvidia-580`, `incus` and the `incus-ui-canonical` Web UI (`/usr/share/incus-ui`) are pre-installed, while `incus.service` is disabled by default.

1. Enable and start `incus.service`, then run initial setup:
   ```bash
   sudo systemctl enable --now incus.service
   sudo incus admin init
   ```
2. Allow DHCP/DNS traffic on the `incusbr0` bridge through `firewalld`:
   ```bash
   sudo firewall-cmd --permanent --zone=trusted --add-interface=incusbr0
   sudo firewall-cmd --reload
   ```
3. Expose the Web UI on port `8443`:
   ```bash
   incus config set core.https_address :8443
   ```
   Open `https://localhost:8443` in your browser and follow the wizard to generate and import the client TLS certificate (`.pfx`).

---

## Repository Structure

- [`Containerfile`](./Containerfile) — Defines the image customization: installs matching `kernel-devel`, Nvidia 580 LTS packages, builds `nvidia-kmod` via `akmodsbuild` and OpenZFS modules via `dkms`, installs Incus Web UI on DX variants, cleans up build-time dependencies, and brands `/usr/lib/os-release`.
- [`.gitea/workflows/check-and-build.yml`](./.gitea/workflows/check-and-build.yml) — Primary Gitea Actions matrix workflow: checks upstream changes (`BASE_IMAGE` digest, Nvidia 580.x, OpenZFS), builds via `podman --remote` on the host daemon, pushes `:latest` and `:latest.YYYYMMDD` to `gitea.asormanni.org`, optionally signs with Cosign, and prunes package versions older than 7 days. Runs weekly every Wednesday at `01:00 UTC` (`02:00 CET` / `03:00 CEST`) or manually via `workflow_dispatch` (`force_build`).
- [`scripts/run-gitea-runner.sh`](./scripts/run-gitea-runner.sh) — Registers and launches an unprivileged rootless `gitea/act_runner` container on Podman.
- [`files/systemd/`](./files/systemd) — Rootless Podman Quadlet units (`gitea-runner-data.volume`, `gitea-act-runner.container`) and runner config (`gitea-runner-config.yaml`).
- [`image-template.env`](./image-template.env) — Image metadata and build parameters (`IMAGE_NAME`, `REPO_ORGANIZATION`, `DEFAULT_TAG`, `BIB_IMAGE`).
- [`Justfile`](./Justfile) — Local build, rechunking, and VM/ISO image generation recipes (`just build`, `just rechunk`, `just build-qcow2`, etc.).
- [`.github/workflows/`](./.github/workflows) — Legacy GitHub Actions workflows preserved for the GitHub mirror (`build.yml`, `build-disk.yml`, `cleanup.yml`).
- [`cosign.pub`](./cosign.pub) — Public key used to verify image signatures.

---

## CI/CD (Gitea Actions & Rootless Runner)

### Required Secrets (Gitea → Settings → Actions → Secrets)

- `REGISTRY_TOKEN` — Gitea personal access token with `write:repository` and `write:package` permissions.
- `SIGNING_SECRET` *(optional)* — Private `cosign.key` contents for image signing.
- `COSIGN_PASSWORD` *(optional)* — Password for `cosign.key`, if set.

### Runner Setup (Rootless Podman Quadlet)

1. Enable the user Podman socket:
   ```bash
   systemctl --user enable --now podman.socket
   ```
2. Register the runner once using [`scripts/run-gitea-runner.sh`](./scripts/run-gitea-runner.sh):
   ```bash
   GITEA_INSTANCE_URL="https://gitea.asormanni.org" \
   GITEA_RUNNER_REGISTRATION_TOKEN="<token>" \
   ./scripts/run-gitea-runner.sh
   ```
3. Copy [`files/systemd/gitea-runner-config.yaml`](./files/systemd/gitea-runner-config.yaml) to `/data/config.yaml` inside the runner volume, install the Quadlet units from [`files/systemd/`](./files/systemd) into `~/.config/containers/systemd/`, and start the service:
   ```bash
   podman cp files/systemd/gitea-runner-config.yaml gitea-act-runner:/data/config.yaml
   podman rm -f gitea-act-runner
   mkdir -p ~/.config/containers/systemd
   cp files/systemd/gitea-runner-data.volume files/systemd/gitea-act-runner.container ~/.config/containers/systemd/
   systemctl --user daemon-reload
   systemctl --user start gitea-act-runner
   ```

---

## Building Locally

You can build the container image locally using `just` (available by default on Universal Blue images) or `podman`:

```bash
# Standard variant using Justfile
just build

# DX variant using Justfile
just build bluefin-dx-nvidia-580 latest ghcr.io/ublue-os/bluefin-dx "Bluefin Classic DX Nvidia 580" bluefin-dx-nvidia-580

# Or directly with Podman (standard / DX)
podman build --no-cache --rm --pull -t bluefin-nvidia-580:latest .
podman build --no-cache --rm --pull \
  --build-arg BASE_IMAGE=ghcr.io/ublue-os/bluefin-dx \
  --build-arg VARIANT_NAME="Bluefin Classic DX Nvidia 580" \
  --build-arg VARIANT_ID=bluefin-dx-nvidia-580 \
  -t bluefin-dx-nvidia-580:latest .
```

To test a locally built image with `bootc` (built as root so it is available in root's container storage):

```bash
sudo just build
sudo bootc switch --transport containers-storage localhost/bluefin-nvidia-580:latest
```

For disk image builds (QCOW2, ISO, raw), see the recipes in [`Justfile`](./Justfile) (e.g. `just build-qcow2`).
