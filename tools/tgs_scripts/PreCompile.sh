#!/bin/bash

./InstallDeps.sh

set -e
set -x

#load dep exports
#need to switch to game dir for Dockerfile weirdness
original_dir=$PWD
cd "$1"
. dependencies.sh
cd "$original_dir"

NEED_BUN_INSTALL=0
if [ -x "$HOME/.bun/bin/bun" ]; then
	export PATH="$HOME/.bun/bin:$PATH"
fi

# If Bun is not present or older than BUN_VERSION, install using the official installer.
if ! command -v bun >/dev/null 2>&1; then
	NEED_BUN_INSTALL=1
else
	INSTALLED_BUN_VERSION=$(bun --version)
	if [ "$(printf '%s\n' "$BUN_VERSION" "$INSTALLED_BUN_VERSION" | sort -V | head -n1)" != "$BUN_VERSION" ]; then
		NEED_BUN_INSTALL=1
	fi
fi

if [ "$NEED_BUN_INSTALL" = "1" ]; then
	echo "Installing Bun $BUN_VERSION..."
	curl -fsSL https://bun.sh/install | bash

	if [ -x "$HOME/.bun/bin/bun" ]; then
		export PATH="$HOME/.bun/bin:$PATH"
	else
		echo "ERROR: Bun installation failed; $HOME/.bun/bin/bun not found"
		exit 1
	fi
fi

INSTALLED_BUN_VERSION=$(bun --version)

echo "Using bun $INSTALLED_BUN_VERSION (minimum required: $BUN_VERSION)"

echo "Installing rust-g ${RUST_G_VERSION}..."
rust_g_download=$(mktemp "$1/.librust_g.so.XXXXXX")
trap 'rm -f -- "$rust_g_download"' EXIT
curl -fsSL "https://github.com/${RUST_G_REPO}/releases/download/${RUST_G_VERSION}/librust_g.so" -o "$rust_g_download"
chmod 755 "$rust_g_download"
mv -f "$rust_g_download" "$1/librust_g.so"
trap - EXIT

# update dreamluau
if [ ! -d "dreamluau" ]; then
	echo "Cloning dreamluau..."
	git clone https://github.com/tgstation/dreamluau
	cd dreamluau
	~/.cargo/bin/rustup target add i686-unknown-linux-gnu
else
	echo "Fetching dreamlaua..."
	cd dreamluau
	git fetch
	~/.cargo/bin/rustup target add i686-unknown-linux-gnu
fi

echo "Deploying Dreamlaua..."
git checkout "$DREAMLUAU_VERSION"
env PKG_CONFIG_ALLOW_CROSS=1 ~/.cargo/bin/cargo build --ignore-rust-version --release --target=i686-unknown-linux-gnu
cp -f target/i686-unknown-linux-gnu/release/libdreamluau.so "$1/libdreamluau.so"
cd ..

# deploy the pinned navmap-pathfinder release
echo "Deploying navmap-pathfinder $NAVMAP_PATHFINDER_VERSION..."
(
	pathfinder_library="$1/libnavmap_pathfinder.so"
	pathfinder_temp="$(mktemp "${pathfinder_library}.XXXXXX")"
	trap 'rm -f -- "$pathfinder_temp"' EXIT

	# BANDASTATION EDIT - download navmap-pathfinder from ss220club fork
	curl -fsSL --retry 3 -o "$pathfinder_temp" \
		"https://github.com/ss220club/navmap-pathfinder/releases/download/v${NAVMAP_PATHFINDER_VERSION}/libnavmap_pathfinder.so"
	printf '%s  %s\n' "$NAVMAP_PATHFINDER_SHA256" "$pathfinder_temp" | sha256sum -c
	chmod 0644 "$pathfinder_temp"
	mv -fT -- "$pathfinder_temp" "$pathfinder_library"
)

# compile tgui
echo "Compiling tgui..."
cd "$1"
env TG_BOOTSTRAP_CACHE="$original_dir" CBT_BUILD_MODE="TGS" tools/bootstrap/javascript.sh tools/build/build.ts
