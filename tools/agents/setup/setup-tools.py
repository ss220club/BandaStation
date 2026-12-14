"""Install pinned MCP runtimes outside the checkout and render its local configuration."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tomllib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'lib'))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from toolkit import ROOT, digest, ordinary, run
from mcp_config import plan_config, write_config


def runtime_files(name: str) -> list[str]:
    files = ['package.json', 'package-lock.json']
    if name != 'browser':
        files.append('index.mjs')
    if name == 'maps':
        files.append('worker-runner.py')
    return files


def runtime_path(name: str, source: Path) -> Path:
    # Keep in sync with mcp/runtime.cjs, including file ordering.
    key = hashlib.sha256(''.join(digest(source/file) for file in runtime_files(name)).encode()).hexdigest()
    return Path(os.environ['LOCALAPPDATA'])/'BandaStation/agent-tools/v2'/name/key


def maps_need_setup(config: bytes | None, node: str) -> bool:
    if not config:
        return False
    name = 'bandastation-maps'
    maps = tomllib.loads(config.decode('utf-8-sig')).get('mcp_servers', {}).get(name)
    if not isinstance(maps, dict) or maps.get('enabled') is not True:
        return False
    cwd, command = maps.get('cwd'), maps.get('command')
    if (not isinstance(cwd, str) or not Path(cwd).is_absolute() or not isinstance(command, str)
            or not Path(command).is_absolute() or Path(command).name.lower() != 'node.exe'):
        return False
    # A previous setup may predate v2 or point to a moved checkout. Only
    # recognize the stock section, never infer ownership from its name alone.
    template = (ROOT/'.AGENTS/templates/codex.toml').read_text(encoding='utf-8-sig')
    expected = tomllib.loads(template)['mcp_servers'].get(name)
    if not expected:
        return False
    launcher = expected['args'][0].replace('{{WORKSPACE}}', cwd)
    if maps != dict(expected, command=command, cwd=cwd, args=[launcher]):
        return False
    if Path(cwd) != ROOT or Path(command) != Path(node):
        return True
    try:
        cache = runtime_path('maps', ROOT/'tools/agents/mcp/maps')
        required = [*runtime_files('maps'), '.installed-lock.sha256', 'node_modules/@modelcontextprotocol/sdk/package.json']
        return not all((cache/file).is_file() for file in required)
    except OSError:
        # Optional maps files must not block a search/browser installation.
        return True


def runtime_packages(lock: dict):
    return [(name, package) for name, package in lock['packages'].items()
            if name.startswith('node_modules/') and not package.get('dev')]


def matches_runtime(root: Path, lock: dict) -> bool:
    for name, package in runtime_packages(lock):
        installed = root/name/'package.json'
        ordinary(installed)
        if not installed.is_file() or json.loads(installed.read_text(encoding='utf-8'))['version'] != package['version']:
            return False
    return True


def runtime_inventory(cache: Path) -> list[dict]:
    entries = []
    base = cache/'node_modules'
    ordinary(base)
    if not base.is_dir():
        raise ValueError('Missing dependency tree: '+str(base))
    for directory, dirs, names in os.walk(base, followlinks=False):
        for name in dirs:
            ordinary(Path(directory)/name)
        for name in names:
            path = Path(directory)/name
            ordinary(path)
            entries.append({'path': path.relative_to(base).as_posix(), 'bytes': path.stat().st_size, 'sha256': digest(path)})
    return sorted(entries, key=lambda entry: entry['path'])


def intact_runtime(cache: Path, lock_hash: str) -> bool:
    receipt = cache/'.installed-files.sha256.json'
    if not receipt.is_file():
        return False
    data = json.loads(receipt.read_text(encoding='utf-8'))
    return data.get('lockSha256') == lock_hash and data.get('files') == runtime_inventory(cache)


def install_runtime(name: str, source: Path, seed: Path | None, repair: bool) -> None:
    cache = runtime_path(name, source)
    ordinary(cache)
    if cache.resolve().is_relative_to(ROOT):
        raise ValueError('Dependencies must be outside the checkout')
    marker = cache/'.bandastation-agent-tools'
    ordinary(marker)
    if cache.exists() and not marker.is_file():
        raise ValueError('Refusing unowned dependency directory: '+str(cache))
    source_lock = source/'package-lock.json'
    lock = json.loads(source_lock.read_text())
    lock_hash = digest(source_lock)
    receipt = cache/'.installed-lock.sha256'
    for file in [*runtime_files(name), '.installed-lock.sha256', '.installed-files.sha256.json']:
        ordinary(cache/file)
    if (not repair and receipt.is_file() and receipt.read_text().strip() == lock_hash
            and all((cache/file).is_file() and digest(cache/file) == digest(source/file) for file in runtime_files(name))
            and matches_runtime(cache, lock) and intact_runtime(cache, lock_hash)):
        print(name+' runtime matches this checkout; installation skipped.')
        return
    if not seed and not repair and not cache.exists():
        # Migrate matching dependencies without modifying the old checkout's runtime.
        legacy = Path(os.environ['LOCALAPPDATA'])/'BandaStation/agent-tools'/name
        ordinary(legacy)
        if ((legacy/marker.name).is_file() and (legacy/'package-lock.json').is_file()
                and digest(legacy/'package-lock.json') == lock_hash and matches_runtime(legacy, lock)
                and intact_runtime(legacy, lock_hash)):
            seed = legacy
    if seed:
        ordinary(seed)
        seed_lock = json.loads((seed/'package-lock.json').read_text(encoding='utf-8'))
        for package_name, package in runtime_packages(lock):
            if seed_lock['packages'].get(package_name, {}).get('version') != package['version']:
                raise ValueError('Seed lock differs: '+package_name)
        if not matches_runtime(seed, lock):
            raise ValueError('Installed seed does not match pinned runtime')
        # Validate every entry before copying; don't import unpinned nested packages.
        for directory, dirs, names in os.walk(seed/'node_modules', followlinks=False):
            for child in [*dirs, *names]:
                ordinary(Path(directory)/child)
    cache.mkdir(parents=True, exist_ok=True)
    marker.write_text('Managed BandaStation '+name+' MCP dependencies', encoding='utf-8')
    for document in runtime_files(name):
        shutil.copyfile(source/document, cache/document)
    receipt.unlink(missing_ok=True)
    if seed:
        for package_name, _ in runtime_packages(lock):
            target = cache/package_name
            ordinary(target)
            shutil.copytree(seed/package_name, target, dirs_exist_ok=True, ignore=shutil.ignore_patterns('node_modules'))
        print('Seeded pinned '+name+' dependencies from existing verified local runtime.')
    else:
        if not shutil.which('npm.cmd'):
            raise ValueError('npm is required for dependency installation')
        # Only fixed npm arguments enter cmd; the managed directory is passed as cwd.
        print(run(['cmd.exe', '/d', '/c', 'npm.cmd', 'ci', '--omit=dev', '--ignore-scripts',
                   '--no-audit', '--no-fund', '--prefer-offline'], cwd=cache).strip())
    if not matches_runtime(cache, lock):
        raise ValueError('Installed '+name+' runtime differs from its lock')
    data = {'lockSha256': lock_hash, 'files': runtime_inventory(cache)}
    (cache/'.installed-files.sha256.json').write_text(json.dumps(data, indent=2)+'\n', encoding='utf-8')
    receipt.write_text(lock_hash+'\n', encoding='utf-8')


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repair', action='store_true')
    parser.add_argument('--config-only', action='store_true')
    parser.add_argument('--with-maps', action='store_true')
    parser.add_argument('--browser-seed', type=Path)
    parser.add_argument('--ripgrep-seed', type=Path)
    parser.add_argument('--maps-seed', type=Path)
    args = parser.parse_args()
    if args.maps_seed and not args.with_maps:
        parser.error('--maps-seed requires --with-maps')
    if os.name != 'nt' or not os.environ.get('LOCALAPPDATA'):
        raise ValueError('This setup requires Windows and LOCALAPPDATA')
    node = shutil.which('node.exe')
    if not node:
        raise ValueError('Node.js is required')
    servers = ('browser', 'ripgrep', 'maps') if args.with_maps else ('browser', 'ripgrep')
    plan = plan_config(ROOT, node, servers)
    print(run(['powershell.exe', '-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
               str(ROOT/'tools/agents/repo/local-only.ps1'), '-Action', 'install'], cwd=ROOT).strip())
    if not args.config_only:
        install_runtime('browser', ROOT/'tools/agents/mcp', args.browser_seed, args.repair)
        install_runtime('ripgrep', ROOT/'tools/agents/mcp/ripgrep', args.ripgrep_seed, args.repair)
        if args.with_maps:
            import importlib.util
            spec = importlib.util.spec_from_file_location('setup_maps', Path(__file__).with_name('setup-maps.py'))
            setup_maps = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(setup_maps)
            setup_maps.install_maps(args.maps_seed, args.repair)
        for launcher in ('playwright-mcp.cjs', 'ripgrep-mcp.cjs'):
            print(run([node, str(ROOT/'tools/agents/mcp'/launcher), '--check'], cwd=ROOT).strip())
    write_config(ROOT, *plan)
    print('PASS: checkout-local MCP config for '+', '.join(servers)+'; global Codex config unchanged.')
    if args.config_only:
        print('SKIP: dependency installation and runtime checks (-ConfigOnly).')
    elif not args.with_maps and maps_need_setup(plan[0], node):
        print('WARNING: bandastation-maps is enabled but its v2 runtime is missing or its paths are stale. '
              'Maps were left unchanged. Run tools/agents/setup-tools.ps1 -WithMaps or tools/agents/setup-maps.ps1.')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        raise SystemExit(str(error)) from error
