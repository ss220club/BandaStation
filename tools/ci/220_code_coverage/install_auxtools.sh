#!/usr/bin/env bash
set -euo pipefail

source dependencies.sh

mkdir -p "$HOME/auxtools"
wget -nv -O - "https://github.com/auxtools/auxtools/releases/download/v${AUXTOOLS_VERSION}/auxtools-linux.tar.gz" | tar -xz -C "$HOME/auxtools"
chmod +x "$HOME/auxtools/auxtools"
