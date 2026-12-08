#!/usr/bin/env bash
set -euo pipefail

MAP="${1:-runtimestation_minimal}"
MAP_CONFIG="${2:-}"
AUXTOOLS_DIR="${AUXTOOLS_DIR:-$HOME/auxtools}"
COVERAGE_OUT="$(pwd)/data/coverage.info"

echo "Running unit tests with auxtools coverage on map: $MAP"

mkdir -p data
rm -f "$COVERAGE_OUT"

tools/deploy.sh ci_test

mkdir -p ci_test/config
mkdir -p ci_test/data

cp tools/ci/ci_config.txt ci_test/config/config.txt
if [ -n "$MAP_CONFIG" ]; then
    echo "$MAP_CONFIG" > ci_test/config/maps.txt
fi

cp "_maps/map_jsons/${MAP}.json" ci_test/data/next_map.json

cd ci_test
"$AUXTOOLS_DIR/auxtools" launch tgstation.dmb \
    --byond "$HOME/BYOND/byond" \
    --no-hot-reload \
    --lcov "$COVERAGE_OUT" \
    -- -close -trusted -verbose -params "log-directory=ci"
cd ..

cat ci_test/data/logs/ci/clean_run.lk
test -s "$COVERAGE_OUT"
