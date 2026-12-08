#!/usr/bin/env bash
set -euo pipefail

source dependencies.sh

AUXTOOLS_DIR="${AUXTOOLS_DIR:-$HOME/auxtools}"
mkdir -p "$AUXTOOLS_DIR"

if [ -x "$AUXTOOLS_DIR/auxtools" ] && [ -f "$AUXTOOLS_DIR/libdebug_server.so" ]; then
    echo "auxtools v${AUXTOOLS_VERSION} already present in $AUXTOOLS_DIR"
    exit 0
fi

TARBALL="/tmp/auxtools-linux.tar.gz"
wget -nv -O "$TARBALL" "https://github.com/auxtools/auxtools/releases/download/v${AUXTOOLS_VERSION}/auxtools-linux.tar.gz"
tar -xzf "$TARBALL" -C "$AUXTOOLS_DIR"
rm -f "$TARBALL"

chmod +x "$AUXTOOLS_DIR/auxtools"
ls -la "$AUXTOOLS_DIR"
