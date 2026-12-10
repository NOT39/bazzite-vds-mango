#!/usr/bin/env bash
set -oue pipefail

# Descobre a versão exata do kernel dentro da imagem Bazzite DX
KERNEL_VER=$(rpm -q --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-ogc || rpm -q --queryformat '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel)
echo "Compilando vds-mango para o kernel: ${KERNEL_VER}"

# Instala todas as dependências necessárias (incluindo Qt6 para a UI do vds-mango)
dnf5 install -y git cmake gcc gcc-c++ make pkgconfig libevdev-devel systemd-devel dbus-devel opus-devel pipewire-devel alsa-lib-devel qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtsvg-devel

# Monta a URL completa do repositório para clonar sem cortes
HOST="github.com"
OWNER="M0n7y5"
REPO="vds-mango"
git clone "https://${HOST}/${OWNER}/${REPO}.git" /tmp/vds-mango
cd /tmp/vds-mango

# Compila o daemon e a interface em userspace
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr
cmake --build build -j"$(nproc)"
cmake --install build

# Compila e instala o módulo do kernel (vds_hcd.ko) contra o kernel exato da imagem
if [ -d "kernel" ]; then
    make -C "/lib/modules/${KERNEL_VER}/build" M="$(pwd)/kernel" modules
    mkdir -p "/lib/modules/${KERNEL_VER}/extra"
    cp kernel/*.ko "/lib/modules/${KERNEL_VER}/extra/"
    depmod -a "${KERNEL_VER}"
fi

# Configura o carregamento automático do módulo no boot
echo "vds_hcd" > /etc/modules-load.d/vds.conf

# Limpa arquivos temporários
rm -rf /tmp/vds-mango

