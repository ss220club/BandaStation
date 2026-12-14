"""Install only the pinned maps MCP runtime and its checkout-local config section."""
from __future__ import annotations

import argparse
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import sys
import urllib.request
from uuid import uuid4

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'lib'))
from toolkit import ROOT, digest, ordinary, run

spec = importlib.util.spec_from_file_location('setup_tools', Path(__file__).with_name('setup-tools.py'))
setup_tools = importlib.util.module_from_spec(spec)
spec.loader.exec_module(setup_tools)
from mcp_config import plan_config, write_config

RENDERER_SHA256 = 'e3967f7d954567497b297e4671d36baef50755126fea5db8608ba6d94042fb82'
RENDERER_URL = 'https://github.com/SpaceManiac/SpacemanDMM/releases/download/suite-1.12/dmm-tools.exe'


def install_renderer() -> None:
    base = Path(os.environ['LOCALAPPDATA'])/'BandaStation/agent-tools'
    cache = base/'v2/renderer'/RENDERER_SHA256
    executable = cache/'dmm-tools.exe'
    ordinary(executable)
    if cache.resolve().is_relative_to(ROOT):
        raise ValueError('Renderer must be outside the checkout')
    cache.mkdir(parents=True, exist_ok=True)
    if executable.exists() and (not executable.is_file() or digest(executable) != RENDERER_SHA256):
        raise ValueError(f'Preserving unrecognized renderer at {executable}. Check and move it before retrying.')
    if not executable.exists():
        temporary = cache/('dmm-tools-'+uuid4().hex+'.download')
        try:
            legacy = base/'maps/dmm-tools.exe'
            ordinary(legacy)
            if legacy.is_file() and digest(legacy) == RENDERER_SHA256:
                shutil.copyfile(legacy, temporary)
            else:
                request = urllib.request.Request(RENDERER_URL, headers={'User-Agent': 'BandaStation-maps-setup/1.0'})
                with urllib.request.urlopen(request, timeout=60) as response, temporary.open('xb') as target:
                    size = 0
                    while chunk := response.read(1024*1024):
                        size += len(chunk)
                        if size > 100*1024*1024:
                            raise ValueError('Pinned renderer download exceeds 100 MiB')
                        target.write(chunk)
            if digest(temporary) != RENDERER_SHA256:
                raise ValueError('Pinned suite-1.12 renderer SHA256 mismatch')
            # On Windows rename fails if a concurrent installer created the destination.
            temporary.rename(executable)
        finally:
            temporary.unlink(missing_ok=True)
    version = run([str(executable), '--version'], cwd=ROOT).strip()
    passes = run([str(executable), 'list-passes'], cwd=ROOT)
    if 'icon-smoothing-2025' not in passes:
        raise ValueError('Pinned renderer lacks icon-smoothing-2025')
    print('PASS: pinned suite-1.12 renderer SHA256; '+version+'; icon-smoothing-2025')


def install_maps(seed: Path | None, repair: bool) -> None:
    setup_tools.install_runtime('maps', ROOT/'tools/agents/mcp/maps', seed, repair)
    install_renderer()
    node = shutil.which('node.exe')
    if not node:
        raise ValueError('Node.js >=20 is required')
    print(run([node, str(ROOT/'tools/agents/mcp/maps-mcp.cjs'), '--check'], cwd=ROOT).strip())


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repair', action='store_true')
    parser.add_argument('--config-only', action='store_true')
    parser.add_argument('--maps-seed', type=Path)
    args = parser.parse_args()
    if os.name != 'nt' or not os.environ.get('LOCALAPPDATA'):
        raise ValueError('This setup requires Windows and LOCALAPPDATA')
    node = shutil.which('node.exe')
    if not node:
        raise ValueError('Node.js >=20 is required')
    plan = plan_config(ROOT, node, ('maps',))
    if not args.config_only:
        install_maps(args.maps_seed, args.repair)
    write_config(ROOT, *plan)
    print('PASS: maps-only checkout config; other tables, global config, Git hooks and excludes preserved.')
    if args.config_only:
        print('SKIP: dependency installation and runtime checks (--config-only).')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        raise SystemExit(str(error)) from error
