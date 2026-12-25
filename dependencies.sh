#!/bin/sh

#Project dependencies file
#Final authority on what's required to fully build the project

# byond version. Also must be updated in .tgs.yml
export BYOND_MAJOR=516
export BYOND_MINOR=1685

# rust-g repository and release tag
export RUST_G_REPO="ss220club/rust-g"
export RUST_G_VERSION="7.0.0-SS220.1.0"

# Bun version
export BUN_VERSION=1.3.5

# SpacemanDMM git tag
export SPACEMAN_DMM_VERSION=suite-1.11

# Python version for mapmerge and other tools
export PYTHON_VERSION=3.11.0

#dreamluau repo
export DREAMLUAU_REPO="tgstation/dreamluau"

#dreamluau git tag
export DREAMLUAU_VERSION=0.1.2

# BANDASTATION EDIT START - pin ss220club/navmap-pathfinder release
# Linux release. Keep the version in sync with code/__DEFINES/navmap_pathfinder.dm.
export NAVMAP_PATHFINDER_VERSION=1.0.14-SS220.1.0
export NAVMAP_PATHFINDER_SHA256=6bc8ecb7e64020aad6cffcd2518d524b9905bd5cdbdd04f1771bae7aba62c2d0
# BANDASTATION EDIT END

# BANDASTATION ADDITION START - PR diff coverage (auxtools)
#auxtools git tag (without leading v)
export AUXTOOLS_VERSION=4.1.0
# BANDASTATION ADDITION END

#hypnagogic repo
export CUTTER_REPO=spacestation13/hypnagogic

#hypnagogic git tag
export CUTTER_VERSION=v5.0.1

