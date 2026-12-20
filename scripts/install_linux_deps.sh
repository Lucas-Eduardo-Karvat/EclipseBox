#!/usr/bin/env bash
set -euo pipefail

echo "Instalando dependências nativas de compilação Flutter Linux + libmpv para o EclipseBox..."
sudo apt update
sudo apt install -y \
  clang \
  cmake \
  ninja-build \
  pkg-config \
  libgtk-3-dev \
  libmpv-dev \
  mpv

echo ""
echo "Dependências instaladas! Execute agora:"
echo "  flutter doctor"
echo "  flutter run -d linux"
