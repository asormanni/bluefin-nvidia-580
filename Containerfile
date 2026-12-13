# Custom Bluefin Classic image with Nvidia 580 LTS support (from negativo17 repo)
# Heavily inspired by https://github.com/serandel/bluefin-dx-slimbook (a big thank you)
# Andrea Sormanni <andrea.sormanni@gmail.com>

ARG BASE_IMAGE=ghcr.io/ublue-os/bluefin

#FROM ${BASE_IMAGE}:stable
FROM ${BASE_IMAGE}:latest

RUN set -eux; \
  KVER=$(rpm -qa kernel --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}'); \
  echo "Building for kernel: ${KVER}"; \
  rpm -e --nodeps kernel-devel-${KVER} 2>/dev/null || true; \
  if ! dnf install -y kernel-devel-${KVER}; then \
  KVER_VER="${KVER%%-*}"; \
  KVER_REST="${KVER#*-}"; \
  KVER_ARCH="${KVER_REST##*.}"; \
  KVER_REL="${KVER_REST%.*}"; \
  dnf install -y "https://kojipkgs.fedoraproject.org/packages/kernel/${KVER_VER}/${KVER_REL}/${KVER_ARCH}/kernel-devel-${KVER}.rpm"; \
  fi; \
  ls -la /usr/src/kernels/; \
  cd /etc/yum.repos.d; \
  wget https://negativo17.org/repos/fedora-nvidia-580.repo; \
  wget -O tailscale.repo https://pkgs.tailscale.com/stable/fedora/tailscale.repo; \
  dnf config-manager setopt tailscale-stable.priority=90 tailscale-stable.enabled=1; \
  dnf config-manager setopt fedora-nvidia-580.priority=90; \
  # packages
  dnf install --disablerepo="fedora-multimedia" -y --setopt=tsflags=noscripts \
  nvidia-driver akmod-nvidia nvidia-settings nvidia-driver-libs.i686 \
  nvidia-driver-cuda libva-nvidia-driver \
  ; \
  chmod 1777 /tmp /var/tmp ; \
  dnf install --disablerepo="fedora-multimedia" -y \
  qemu \
  qemu-kvm \
  qemu-user-static \
  qemu-user-binfmt \
  qemu-block-* \
  qemu-audio-* \
  qemu-ui-* \
  edk2-ovmf \
  edk2-aarch64 \
  edk2-riscv64 \
  swtpm \
  swtpm-tools \
  guestfs-tools \
  libvirt \
  virt-manager \
  git-delta \
  waydroid waydroid-selinux \
  pass \
  cups-pdf \
  ; \
  dnf upgrade --refresh tailscale -y ; \
  dnf clean all; \
  echo; \
  mkdir -p /var/lib/akmods; \
  chown akmods:akmods /var/lib/akmods; \
  ARCH=$(uname -m); \
  for MODULE in nvidia-kmod ; do \
  SRPM=$(ls /usr/src/akmods/${MODULE}-*.src.rpm); \
  echo "Building ${MODULE} akmod RPM for kernel ${KVER}..."; \
  su -s /bin/bash akmods -c "cd /var/lib/akmods && HOME=/var/lib/akmods akmodsbuild --target ${ARCH} --kernels ${KVER} ${SRPM}"; \
  done; \
  dnf install -y /var/lib/akmods/kmod-nvidia-${KVER}-*.rpm; \
  # OpenZFS official repository (Fedora 45 uses zfs-dkms; no prebuilt kmod-zfs RPMs in repo)
  rpm -e --nodeps zfs-fuse 2>/dev/null || true; \
  dnf install -y "https://zfsonlinux.org/fedora/zfs-release-3-2$(rpm --eval '%{dist}').noarch.rpm"; \
  dnf install -y zfs zfs-dkms; \
  ZFS_VER=$(rpm -q --queryformat '%{VERSION}' zfs-dkms); \
  echo "Building ZFS DKMS modules ${ZFS_VER} for kernel ${KVER}..."; \
  dkms install -m zfs -v "${ZFS_VER}" -k "${KVER}" --force; \
  ls -la /usr/lib/modules/${KVER}/extra/ || echo "Checking module location..."; \
  dnf remove -y akmod-nvidia; \
  rpm -e --nodeps kernel-devel-${KVER} kernel-devel-matched-${KVER} 2>/dev/null || true; \
  dnf clean all ; \
  cp -a /usr/share/rpm /usr/share/rpm-tmp && \
  rm -rf /usr/share/rpm && \
  mv /usr/share/rpm-tmp /usr/share/rpm && \
  rpmdb --rebuilddb ; \
  # Creazione esplicita dell'utente qemu (fallback se gli script RPM falliscono)
  getent group qemu || groupadd --system qemu ; \
  getent passwd qemu || useradd --system --gid qemu --groups kvm --no-create-home --home-dir / --shell /sbin/nologin --comment "QEMU virtual machine user" qemu ; \
  # Rimosso il flag --now perché systemd non gira durante la build del container
  systemctl enable virtqemud.socket ;

# Install Incus Web UI (only on variants where incusd is present, e.g. bluefin-dx)
RUN set -eux; \
  if [ -x /usr/libexec/incus/incusd ]; then \
    INCUS_UI_BASE="https://pkgs.zabbly.com/incus/stable/pool/main/i/incus"; \
    INCUS_UI_DEB=$(curl -fsSL "${INCUS_UI_BASE}/" | grep -oE 'incus-ui-canonical[^"<>]+_amd64\.deb' | sort -V | tail -n 1); \
    mkdir -p /tmp/incus-ui /usr/share/incus-ui /usr/lib/systemd/system/incus.service.d; \
    curl -fsSL "${INCUS_UI_BASE}/${INCUS_UI_DEB}" -o /tmp/incus-ui/incus-ui.deb; \
    (cd /tmp/incus-ui && ar x incus-ui.deb && tar -xf data.tar.* --strip-components=4 -C /usr/share/incus-ui ./opt/incus/ui); \
    printf '[Service]\nEnvironment=INCUS_UI=/usr/share/incus-ui\n' > /usr/lib/systemd/system/incus.service.d/10-ui.conf; \
    rm -rf /tmp/incus-ui; \
  fi

ARG VARIANT_NAME="Bluefin Classic Nvidia 580"
ARG VARIANT_ID="bluefin-nvidia-580"

# Customize os-release for bootloader branding 
RUN set -eux; \
  NVIDIA_DIGEST=580-LTS; \
  CURRENT_VERSION=$(grep '^VERSION=' /usr/lib/os-release | cut -d'"' -f2); \
  NVIDIA_SHORT=$(echo "${NVIDIA_DIGEST}" | cut -c1-3); \
  NEW_VERSION="${CURRENT_VERSION} + Nvidia ${NVIDIA_SHORT}"; \
  sed -i "s/^NAME=.*/NAME=\"${VARIANT_NAME}\"/" /usr/lib/os-release; \
  sed -i "s/^VERSION=.*/VERSION=\"${NEW_VERSION}\"/" /usr/lib/os-release; \
  sed -i "s/^PRETTY_NAME=.*/PRETTY_NAME=\"${VARIANT_NAME} (${NEW_VERSION})\"/" /usr/lib/os-release; \
  sed -i "s/^VARIANT_ID=.*/VARIANT_ID=${VARIANT_ID}/" /usr/lib/os-release; \
  sed -i "s|^HOME_URL=.*|HOME_URL=\"https://github.com/asormanni/bluefin-nvidia-580\"|" /usr/lib/os-release
