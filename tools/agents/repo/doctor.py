"""Check the current checkout without installing dependencies or opening user profiles."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tomllib

ROOT = Path(__file__).resolve().parents[3]
TOOLS = ROOT / 'tools/agents'
SERVERS = {'ripgrep': ('ripgrep-mcp.cjs', 'test-ripgrep-mcp.cjs'),
           'browser': ('playwright-mcp.cjs', 'test-mcp.cjs'),
           'maps': ('maps-mcp.cjs', 'test-maps-mcp.cjs')}


def version(command):
    result = subprocess.run([command, '--version'], cwd=ROOT, timeout=15, check=True,
                            capture_output=True, encoding='utf-8', errors='replace')
    info = result.stdout.strip().split('\n')[0]
    if command == 'node' and int(info.lstrip('v').split('.')[0]) < 20:
        raise ValueError('Node.js >=20 is required, got ' + info)
    return info


def check_dreamchecker(explicit, run):
    pins = (ROOT / 'dependencies.sh').read_text(encoding='utf-8')
    pin = re.search(r'^export SPACEMAN_DMM_VERSION=suite-(\d+\.\d+(?:\.\d+)?)\s*$', pins, re.M)
    if not pin:
        raise ValueError('Missing SPACEMAN_DMM_VERSION')
    release = pin[1]
    cached = Path(os.environ['LOCALAPPDATA']) / 'BandaStation/agent-tools/dreamchecker' / ('suite-' + release) / 'dreamchecker.exe'
    executable = explicit or (cached if cached.is_file() else shutil.which('dreamchecker'))
    if not executable:
        raise ValueError('Install suite-' + release + ' in PATH or specify -DreamChecker')
    info = version(executable)
    expected = release + '.0' if release.count('.') == 1 else release
    if info.split()[:2] != ['dreamchecker', expected]:
        raise ValueError('Expected DreamChecker ' + expected + ', got ' + info)
    print('PASS: DreamChecker', expected, executable, flush=True)
    if run:
        subprocess.run([executable, '-e', 'tgstation.dme'], cwd=ROOT, timeout=300, check=True)
        print('PASS: dreamchecker -e tgstation.dme (exit 0)')


def check_server(name, section, smoke):
    launcher, test = SERVERS[name]
    if not isinstance(section, dict):
        raise ValueError('missing or invalid project MCP table')
    if section.get('enabled', True) is False:
        print('SKIP:', name, 'disabled in checkout config')
        return
    node = shutil.which('node.exe')
    if (not node or Path(section.get('command', '')) != Path(node)
            or Path(section.get('cwd', '')) != ROOT
            or section.get('args') != [(TOOLS / 'mcp' / launcher).as_posix()]):
        setup = 'setup-maps.ps1' if name == 'maps' else 'setup-tools.ps1'
        raise ValueError(f'check Node and launch paths, rerun tools/agents/{setup} -ConfigOnly')
    subprocess.run([node, TOOLS / 'mcp' / launcher, '--check'], cwd=ROOT, timeout=45, check=True)
    if smoke:
        subprocess.run([node, TOOLS / 'tests' / test], cwd=ROOT, timeout=360, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dreamchecker')
    parser.add_argument('--run-dreamchecker', action='store_true')
    parser.add_argument('--smoke', action='store_true')
    args = parser.parse_args()
    errors = []

    def check(label, probe):
        try:
            probe()
        except (OSError, ValueError, TypeError, KeyError, subprocess.SubprocessError) as error:
            errors.append(label)
            print('FAIL:', label, error, flush=True)

    print('Python', sys.version.split()[0], ' / checkout', ROOT)
    for binary in ('git', 'rg', 'node'):
        check(binary, lambda: print('PASS:', binary, version(binary), flush=True))
    check('DreamChecker', lambda: check_dreamchecker(args.dreamchecker, args.run_dreamchecker))
    config = ROOT / '.codex/config.toml'
    try:
        servers = tomllib.loads(config.read_text(encoding='utf-8-sig')).get('mcp_servers', {})
        if not isinstance(servers, dict):
            raise ValueError('Invalid mcp_servers')
    except (OSError, ValueError):
        print('FAIL: missing or invalid .codex/config.toml. Check tools/agents/setup-tools.ps1.')
        return 1
    for name in SERVERS:
        section = servers.get('bandastation-' + name)
        if name == 'maps' and section is None:
            print('SKIP: optional maps MCP not configured (setup-maps.ps1)')
            continue
        check(name, lambda: check_server(name, section, args.smoke))
    if not args.smoke:
        print('SKIP: real MCP calls (use -Smoke).')
    print('Check the client tool list separately after reconnecting.')
    return int(bool(errors))


if __name__ == '__main__':
    sys.exit(main())
