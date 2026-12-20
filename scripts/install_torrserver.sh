#!/usr/bin/env bash
set -euo pipefail

BIN_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/dev.karvat.eclipsebox.eclipse_box/bin"
BIN_PATH="$BIN_DIR/TorrServer"

mkdir -p "$BIN_DIR"
echo "Baixando TorrServer-linux-amd64 para $BIN_PATH ..."
curl -fsSL "https://github.com/YouROK/TorrServer/releases/latest/download/TorrServer-linux-amd64" -o "$BIN_PATH.part"
mv "$BIN_PATH.part" "$BIN_PATH"
chmod +x "$BIN_PATH"
echo "TorrServer pronto em $BIN_PATH"
