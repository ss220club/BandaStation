#!/bin/bash
set -euo pipefail

MAP=$1
MAP_CONFIG=${2:-""}

echo Testing $MAP

tools/deploy.sh ci_test

mkdir -p ci_test/config
mkdir -p ci_test/data

#test config
cp tools/ci/ci_config.txt ci_test/config/config.txt
if [ -n "$MAP_CONFIG" ]; then
    echo "$MAP_CONFIG" > ci_test/config/maps.txt
fi

#set the map
cp _maps/map_jsons/$MAP.json ci_test/data/next_map.json

AUXTOOLS_BIN="${AUXTOOLS_DIR:-$HOME/auxtools}/auxtools"
if [ -n "${COVERAGE_OUTPUT:-}" ] && [ -x "$AUXTOOLS_BIN" ]; then
    COVERAGE_ABS="$(realpath -m "$COVERAGE_OUTPUT")"
    mkdir -p "$(dirname "$COVERAGE_ABS")"
    rm -f "$COVERAGE_ABS"
    cd ci_test
    "$AUXTOOLS_BIN" launch tgstation.dmb \
        --byond "$HOME/BYOND/byond" \
        --no-hot-reload \
        --lcov "$COVERAGE_ABS" \
        -- -close -trusted -verbose -params "log-directory=ci"
else
    cd ci_test
    DreamDaemon tgstation.dmb -close -trusted -verbose -params "log-directory=ci"
fi

cd ..

mkdir -p data
if [ -d "ci_test/data/screenshots_new" ]; then
    mkdir -p data/screenshots_new
    cp -r ci_test/data/screenshots_new data/screenshots_new
fi
cp ci_test/data/unit_tests.json data/unit_tests.json

cat ci_test/data/logs/ci/clean_run.lk
