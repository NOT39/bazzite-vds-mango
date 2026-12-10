#!/usr/bin/env bash
set -oue pipefail

# Descobre a versão exata do kernel dentro da imagem Bazzite DX
KERNEL_VER=$(rpm -q --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-ogc || rpm -q --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel)
echo "Compilando vds-mango para o kernel: ${KERNEL_VER}"

# Instala todas as dependências necessárias
dnf5 install -y git cmake gcc gcc-c++ make pkgconfig libevdev-devel systemd-devel dbus-devel opus-devel pipewire-devel alsa-lib-devel qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtsvg-devel

# Clona o repositório vds-mango
HOST="github.com"
OWNER="M0n7y5"
REPO="vds-mango"
git clone "https://${HOST}/${OWNER}/${REPO}.git" /tmp/vds-mango
cd /tmp/vds-mango

# Compila e instala o daemon e a interface em userspace
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build -j"$(nproc)"
cmake --install build

# Localiza a pasta do módulo de kernel (Kbuild) e compila o vds_hcd.ko
KMOD_DIR=$(dirname "$(find . -maxdepth 3 -name "Kbuild" | head -n 1)")
if [ -n "${KMOD_DIR}" ] && [ "${KMOD_DIR}" != "." ]; then
    echo "Compilando módulo de kernel em: ${KMOD_DIR}"
    make -C "/lib/modules/${KERNEL_VER}/build" M="$(pwd)/${KMOD_DIR}" modules
    mkdir -p "/lib/modules/${KERNEL_VER}/extra"
    cp "${KMOD_DIR}"/*.ko "/lib/modules/${KERNEL_VER}/extra/"
    depmod -a "${KERNEL_VER}"
fi

# Instala regras udev se existirem no repositório
if ls udev/*.rules 1> /dev/null 2>&1; then
    mkdir -p /etc/udev/rules.d
    cp udev/*.rules /etc/udev/rules.d/
fi

# Configura o carregamento automático do módulo no boot
echo "vds_hcd" > /etc/modules-load.d/vds.conf

# Limpa arquivos temporários
rm -rf /tmp/vds-mango
