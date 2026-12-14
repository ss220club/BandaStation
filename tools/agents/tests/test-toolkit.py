"""Exercise portable export/install and local Git guards only in disposable repositories."""
from __future__ import annotations
import json
import importlib.util
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import tomllib

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'lib'))
from toolkit import ROOT, digest, ordinary, RUNTIME_PATHS

LEGACY_GUARD = br"""#!/bin/sh
# Managed BandaStation agent runtime guard v2.
# Shared instructions/tools are versioned; generated config and task state stay local.
git diff --cached --name-only --diff-filter=ACMRD | awk '
{ name = tolower($0) }
name ~ /^\.codex\// || name ~ /^task_state\// || name ~ /^\.agents\/local\// {
    print "Commit blocked: local runtime file " $0 > "/dev/stderr"
    blocked = 1
}
END { exit blocked ? 1 : 0 }
'
"""


def run(*command: str, reject: str | None = None, cwd: Path | None = None) -> str:
    result = subprocess.run(command, cwd=cwd, capture_output=True, encoding='utf-8', errors='replace', timeout=300,
                            env={**os.environ, 'PYTHONIOENCODING': 'utf-8', 'PYTHONDONTWRITEBYTECODE': '1',
                                 'GIT_CONFIG_GLOBAL': os.devnull, 'GIT_CONFIG_NOSYSTEM': '1'})
    output = result.stdout+result.stderr
    if reject is None and result.returncode:
        raise ValueError(output)
    if reject is not None and (not result.returncode or reject not in output):
        raise ValueError('Expected refusal '+reject+'; got: '+output)
    return output


def repository(stage: Path, name: str) -> Path:
    root = stage/name
    (root/'modular_bandastation').mkdir(parents=True)
    (root/'tgstation.dme').write_text('#include "modular_bandastation/modular_bandastation.dme"\n', encoding='utf-8')
    (root/'modular_bandastation/modular_bandastation.dme').write_text('// test-only fixture\n', encoding='utf-8')
    run('git', 'init', '-q', str(root))
    run('git', '-C', str(root), 'add', '--', 'tgstation.dme', 'modular_bandastation/modular_bandastation.dme')
    run('git', '-C', str(root), '-c', 'user.name=Toolkit verification', '-c', 'user.email=toolkit-fixture@localhost',
        '-c', 'commit.gpgSign=false', 'commit', '-q', '-m', 'Disposable fixture baseline')
    return root


def install(bundle: Path, destination: Path, *flags: str, reject: str | None = None) -> str:
    return run('powershell.exe', '-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', str(bundle/'Install.ps1'),
               '-Repository', str(destination), *flags, reject=reject)


def guard(root, action, reject=None):
    return run('powershell.exe', '-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
               str(root/'tools/agents/repo/local-only.ps1'), '-Action', action, reject=reject)


def check_rebase(stage, bundle):
    root = repository(stage, 'rebase')
    inspector = root/'tools/agents/repo/inspect-repo.py'
    inspector.parent.mkdir(parents=True)
    shutil.copyfile(bundle/'payload/tools/agents/repo/inspect-repo.py', inspector)
    git = ('git', '-c', 'user.name=Toolkit verification', '-c', 'user.email=toolkit-fixture@localhost')
    for branch in ('left', 'right'):
        run(*git, 'checkout', '-q', '-b', branch, 'HEAD' if branch == 'left' else 'HEAD^', cwd=root)
        (root/'tgstation.dme').write_text(branch+'\n', encoding='utf-8')
        run(*git, 'commit', '-qam', branch, cwd=root)
    for backend in ('merge', 'apply'):
        # A conflicting edit leaves each Git backend paused in its real state directory.
        run(*git, 'rebase', '--'+backend, 'left', cwd=root, reject='')
        status = json.loads(run(sys.executable, '-B', str(inspector), 'status', cwd=root))
        if status['rebase'] != 'rebase-'+backend or status['mergeHead'] is not None:
            raise ValueError('Inspector missed an in-progress rebase with backend '+backend)
        run(*git, 'rebase', '--abort', cwd=root)
    if json.loads(run(sys.executable, '-B', str(inspector), 'status', cwd=root))['rebase'] is not None:
        raise ValueError('Inspector still reports a rebase after abort')
    print('PASS: inspector recognizes real rebase-merge and rebase-apply conflicts and abort')


def check_map_hooks(stage, bundle):
    root = repository(stage, 'hook compatibility')
    hook = root/'.git/hooks/pre-commit'
    hook.write_bytes(b'#!/bin/sh\nexec tools/hooks/pre-commit.hook "$@"\n')
    # Older checkouts already have this mapmerge wrapper. Exercise the guard
    # independently of whether a Python distribution with pygit2 is available.
    hooks = root/'tools/hooks'
    hooks.mkdir(parents=True)
    map_hook = hooks/'pre-commit.hook'
    map_hook.write_bytes(b'#!/bin/sh\necho mapmerge-called\n')
    install(bundle, root)
    combined = hook.read_bytes()
    if run('git', 'hook', 'run', 'pre-commit', cwd=root).count('mapmerge-called') != 1:
        raise ValueError('Existing mapmerge hook lost or duplicated')
    guarded = root/'task_state/задача.txt'
    guarded.parent.mkdir()
    guarded.write_text('fixture')
    run('git', 'add', '-f', '--', 'task_state', cwd=root)
    output = run('git', 'hook', 'run', 'pre-commit', cwd=root, reject='Commit blocked')
    if 'mapmerge-called' in output:
        raise ValueError('Mapmerge ran before protection of the index')
    run('git', 'reset', '-q', 'HEAD', '--', 'task_state', cwd=root)
    print('PASS: existing mapmerge chained once; quoted runtime paths blocked before mapmerge')

    dependencies = ROOT/'dependencies.sh'
    if not dependencies.is_file() or not (ROOT/'tools/hooks/install.py').is_file():
        print('SKIP: project mapmerge installer unavailable in portable fixture')
        return
    version = re.search(r'^export PYTHON_VERSION=(\S+)', dependencies.read_text(encoding='utf-8'), re.M)[1]
    cache = Path(os.environ.get('TG_BOOTSTRAP_CACHE') or ROOT/'tools/bootstrap/.cache')
    python = cache.resolve()/('python-'+version)/'python.exe'
    if not python.is_file() or run(str(python), '-B', '-c',
                                   'import importlib.util; print(bool(importlib.util.find_spec("pygit2")))').strip() != 'True':
        print('SKIP: project Python with pygit2 unavailable, no bootstrap or network requested')
        return
    for path in (ROOT/'tools/hooks').iterdir():
        if path.name in ('install.py', '.gitattributes') or path.suffix in ('.hook', '.merge'):
            shutil.copyfile(path, hooks/path.name)
    # Verify a real Git checkout and the real pre-commit.hook. Keep bootstrap
    # offline and record exactly what command the wrapper would have run.
    bootstrap = root/'tools/bootstrap'
    bootstrap.mkdir()
    shutil.copyfile(ROOT/'tools/bootstrap/.gitattributes', bootstrap/'.gitattributes')
    (bootstrap/'python').write_bytes(b'#!/bin/sh\necho "invoked $*"\n')
    run('git', '-c', 'core.autocrlf=true', 'add', '--', 'tools/hooks', 'tools/bootstrap', cwd=root)
    # Git can skip a freshly staged file whose stat data still matches the index.
    scripts = (map_hook, bootstrap/'python', *hooks.glob('*.merge'))
    for path in scripts:
        path.unlink()
    run('git', '-c', 'core.autocrlf=true', 'checkout-index', '--force', '--all', cwd=root)
    for path in scripts:
        if b'\r' in path.read_bytes():
            raise ValueError('Git checkout broke shell line endings: '+path.name)
    installer = (str(python), '-B', '-X', 'utf8', str(hooks/'install.py'))
    template = (root/'.AGENTS/templates/pre-commit').read_bytes()
    # Existing worktrees may keep CRLF bytes even after pulling .gitattributes.
    run(*installer, cwd=root)
    original = {path: path.read_bytes() for path in scripts}
    for path in scripts:
        path.write_bytes(original[path].replace(b'\n', b'\r\n'))
    protected = {path: digest(path) for path in (*scripts, hook, root/'.git/config', root/'.git/index')}
    output = run(*installer, cwd=root)
    if 'CRLF' not in output or any(path.relative_to(root).as_posix() not in output for path in scripts):
        raise ValueError('CRLF diagnostic omitted an affected shell script')
    if any(digest(path) != expected for path, expected in protected.items()):
        raise ValueError('CRLF preflight modified a script, Git config, index or hook')
    for path, data in original.items():
        path.write_bytes(data)
    if 'CRLF' in run(*installer, cwd=root):
        raise ValueError('Unexpected CRLF warning on a clean LF checkout')
    print('PASS: old CRLF checkout diagnosed on reinstall without rewriting existing files')
    other_hook = hook.with_name('post-commit')
    other_hook.write_bytes(b'local hook')
    run('git', 'config', 'merge.dmi.driver', 'local driver', cwd=root)
    for previous in (None, template, LEGACY_GUARD):
        if previous is None:
            hook.unlink()
        else:
            hook.write_bytes(previous)
        run(*installer, cwd=root)
        guard(root, 'install')
        run(*installer, cwd=root)
        if hook.read_bytes() != combined or 'mapmerge' not in guard(root, 'check'):
            raise ValueError('Incompatible hooks after installation or reinstallation')
        if run('git', 'hook', 'run', 'pre-commit', cwd=root).count('invoked -m mapmerge2.precommit') != 1:
            raise ValueError('Mapmerge entry point was not invoked exactly once')
        run(*installer, '--uninstall', cwd=root)
        if hook.read_bytes() != template or other_hook.read_bytes() != b'local hook':
            raise ValueError('Mapmerge uninstall changed the guard or unrelated hook')
        if run('git', 'config', '--get', 'merge.dmi.driver', cwd=root).strip() != 'local driver':
            raise ValueError('Mapmerge changed a custom merge driver')
    custom = template + b'# local extension\n'
    hook.write_bytes(custom)
    run(*installer, cwd=root)
    run(*installer, '--uninstall', cwd=root)
    if hook.read_bytes() != custom:
        raise ValueError('Mapmerge replaced an extended guard')
    print('PASS: mapmerge and guard in both installation orders, v2 upgrade, reinstall and selective uninstall')


def main() -> None:
    # Windows runners may expose TEMP under an 8.3 alias while setup resolves the full checkout path.
    stage = Path(tempfile.mkdtemp(prefix='bandastation-agent-test-')).resolve(strict=True)
    temporary_root = Path(tempfile.gettempdir()).resolve()
    global_config = Path.home()/'.codex/config.toml'
    global_hash = digest(global_config) if global_config.exists() else None
    toolkit = ROOT/'tools/agents/lib/toolkit.py'
    try:
        specification = importlib.util.spec_from_file_location('setup_tools', ROOT/'tools/agents/setup/setup-tools.py')
        setup = importlib.util.module_from_spec(specification)
        specification.loader.exec_module(setup)
        runtime = stage/'runtime-fixture'
        (runtime/'node_modules/example').mkdir(parents=True)
        example = runtime/'node_modules/example/index.js'
        example.write_text('// original\n', encoding='utf-8')
        receipt = {'lockSha256': 'fixture-lock', 'files': setup.runtime_inventory(runtime)}
        (runtime/'.installed-files.sha256.json').write_text(json.dumps(receipt), encoding='utf-8')
        if not setup.intact_runtime(runtime, 'fixture-lock'):
            raise ValueError('Fresh runtime inventory rejected')
        example.write_text('// modified\n', encoding='utf-8')
        if setup.intact_runtime(runtime, 'fixture-lock'):
            raise ValueError('Modified runtime file accepted')
        example.unlink()
        if setup.intact_runtime(runtime, 'fixture-lock'):
            raise ValueError('Deleted runtime file accepted')
        saved_local_data = os.environ['LOCALAPPDATA']
        try:
            os.environ['LOCALAPPDATA'] = str(stage/'fake-local')
            foreign = setup.runtime_path('browser', ROOT/'tools/agents/mcp')
            foreign.mkdir(parents=True)
            (foreign/'keep.txt').write_text('foreign sentinel')
            try:
                setup.install_runtime('browser', ROOT/'tools/agents/mcp', None, False)
            except ValueError as error:
                if 'unowned dependency directory' not in str(error):
                    raise
            else:
                raise ValueError('Foreign dependency directory accepted')
            if (foreign/'keep.txt').read_text() != 'foreign sentinel' or len(list(foreign.iterdir())) != 1:
                raise ValueError('Foreign dependency directory changed')
        finally:
            os.environ['LOCALAPPDATA'] = saved_local_data
        print('PASS: SHA256 runtime inventory rejects modified/deleted files; foreign dependency cache preserved')
        bundle = stage/'bundle'
        run(sys.executable, '-B', str(toolkit), 'export', '--destination', str(bundle))
        run(sys.executable, '-B', str(toolkit), 'verify', '--bundle', str(bundle))
        original = (bundle/'payload/AGENTS.md').read_bytes()
        (bundle/'payload/AGENTS.md').write_bytes(original+b'\nchanged\n')
        run(sys.executable, '-B', str(toolkit), 'verify', '--bundle', str(bundle), reject='Bundle checksum mismatch')
        (bundle/'payload/AGENTS.md').write_bytes(original)
        (bundle/'unlisted.txt').write_text('test')
        run(sys.executable, '-B', str(toolkit), 'verify', '--bundle', str(bundle), reject='unlisted files')
        (bundle/'unlisted.txt').unlink()
        run(sys.executable, '-B', str(toolkit), 'export', '--destination', str(bundle), reject='never overwrites')
        print('PASS: export/manifest SHA256; tamper and unlisted-file detection; no overwrite')
        check_rebase(stage, bundle)

        root = repository(stage, 'checkout Кириллица с пробелом')
        baseline_head = run('git', '-C', str(root), 'rev-parse', 'HEAD')
        baseline_index = digest(root/'.git/index')
        product_hashes = {p: digest(root/p) for p in ('tgstation.dme', 'modular_bandastation/modular_bandastation.dme')}
        install(bundle, root)
        manifest = json.loads((bundle/'manifest.json').read_text(encoding='utf-8'))
        for entry in manifest['files']:
            if entry['path'].startswith('payload/'):
                relative = entry['path'].removeprefix('payload/')
                if digest(root/relative) != entry['sha256']:
                    raise ValueError('Installed bytes differ: '+relative)
        if digest(root/'.git/index') != baseline_index or run('git', '-C', str(root), 'rev-parse', 'HEAD') != baseline_head:
            raise ValueError('Installer changed index/history')
        visible = run('git', '-C', str(root), 'ls-files', '--others', '--exclude-standard').splitlines()
        if not all(name in visible for name in ('AGENTS.md', '.AGENTS/README.md', 'tools/agents/setup-tools.ps1')):
            raise ValueError('Shared toolkit sources are hidden from Git')
        if any(name.startswith(('.codex/', 'task_state/')) for name in visible):
            raise ValueError('Runtime files leaked into Git status')
        config = tomllib.loads((root/'.codex/config.toml').read_text(encoding='utf-8'))
        for server in config['mcp_servers'].values():
            if (Path(server['cwd']).resolve() != root.resolve()
                    or not Path(server['args'][0]).is_relative_to(root)
                    or not Path(server['args'][0]).is_file()):
                raise ValueError('Machine paths were not regenerated for the checkout')
        if (root/'task_state').exists():
            raise ValueError('Installer imported task history')
        if any(entry['path'].startswith(('state/', 'machine/', 'payload/.codex/', 'payload/task_state/',
                                          'payload/.AGENTS/docs/', 'payload/.AGENTS/local/')) for entry in manifest['files']):
            raise ValueError('Export contains local data or review history')
        install(bundle, root)
        # Shared sources may be staged and tracked; the guard must allow both.
        run('git', '-C', str(root), 'add', '--', 'AGENTS.md', '.AGENTS', 'tools/agents')
        shared_index = digest(root/'.git/index')
        install(bundle, root)
        if digest(root/'.git/index') != shared_index:
            raise ValueError('Reinstall changed staged shared sources')
        run('git', '-C', str(root), 'hook', 'run', 'pre-commit')
        run('git', '-C', str(root), '-c', 'user.name=Toolkit verification', '-c', 'user.email=toolkit-fixture@localhost',
            '-c', 'commit.gpgSign=false', 'commit', '-q', '-m', 'Disposable shared toolkit')
        install(bundle, root)
        if run('git', '-C', str(root), 'status', '--porcelain').strip():
            raise ValueError('Reinstall changed tracked toolkit sources')
        # Deliberately stage ignored fixtures only in this disposable repository to exercise the guard.
        for relative in ('task_state/probe/TODO.md', '.AGENTS/local/probe/TODO.md'):
            target = root/relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text('local fixture only', encoding='utf-8')
        run('git', '-C', str(root), 'add', '-f', '--', '.codex/config.toml', 'task_state', '.AGENTS/local')
        refusal_index = digest(root/'.git/index')
        output = run('git', '-C', str(root), 'hook', 'run', 'pre-commit', reject='Commit blocked: local runtime file')
        if not all(name in output for name in ('.codex/config.toml', 'task_state/probe/TODO.md', '.AGENTS/local/probe/TODO.md')):
            raise ValueError('Hook missed a staged runtime path')
        guard(root, 'check', reject='Local runtime files are tracked/staged')
        install(bundle, root, reject='runtime paths overlap tracked/staged files')
        if digest(root/'.git/index') != refusal_index:
            raise ValueError('Runtime refusal changed the index')
        run('git', '-C', str(root), 'reset', '-q', 'HEAD', '--', *RUNTIME_PATHS)
        print('PASS: install/reinstall; regenerated paths with Cyrillic/spaces; no task/machine export')
        print('PASS: shared sources stage/commit normally; guard rejects runtime fixtures; index/history preserved')

        agents = root/'AGENTS.md'
        agents.write_bytes(original+b'\nlocal sentinel\n')
        custom_hash = digest(agents)
        install(bundle, root, reject='Existing local file differs')
        if digest(agents) != custom_hash:
            raise ValueError('Custom instructions overwritten')
        agents.write_bytes(original)
        hook = root/'.git/hooks/pre-commit'
        managed_hook = hook.read_bytes()
        hook.write_bytes(LEGACY_GUARD)
        guard(root, 'install')
        if hook.read_bytes() != managed_hook:
            raise ValueError('Legacy guard was not upgraded')
        for custom in (b'#!/bin/sh\n# custom hook sentinel\n', LEGACY_GUARD+b'# local\n', managed_hook+b'# local\n'):
            hook.write_bytes(custom)
            if 'Custom pre-commit' not in guard(root, 'check') or 'Custom pre-commit' not in guard(root, 'install'):
                raise ValueError('Custom hook was not reported')
            if hook.read_bytes() != custom:
                raise ValueError('Custom hook overwritten')
        hook.write_bytes(managed_hook)
        config_path = root/'.codex/config.toml'
        managed_config = config_path.read_bytes()
        extended = managed_config+b'\n[custom]\nkeep = true\n'
        config_path.write_bytes(extended)
        install(bundle, root)
        if config_path.read_bytes() != extended:
            raise ValueError('Installer overwrote a local extension to the generated config')
        conflict = b'[mcp_servers.bandastation-browser]\ncommand = "custom"\n'
        config_path.write_bytes(conflict)
        install(bundle, root, reject='Custom .codex/config.toml is preserved')
        if config_path.read_bytes() != conflict:
            raise ValueError('Custom config overwritten')
        config_path.write_bytes(managed_config)
        run('git', '-C', str(root), 'config', 'core.hooksPath', '.custom-hooks')
        if 'Custom core.hooksPath' not in install(bundle, root) or 'Custom core.hooksPath' not in guard(root, 'check'):
            raise ValueError('Custom core.hooksPath was not reported')
        if (root/'.custom-hooks').exists() or hook.read_bytes() != managed_hook:
            raise ValueError('Custom hooksPath was not preserved')
        run('git', '-C', str(root), 'config', '--unset', 'core.hooksPath')
        agents.write_bytes(original+b'\nstaged sentinel\n')
        run('git', '-C', str(root), 'add', '--', 'AGENTS.md')
        staged_index = digest(root/'.git/index')
        install(bundle, root, reject='Existing local file differs')
        if digest(root/'.git/index') != staged_index:
            raise ValueError('Refusal changed user index')
        agents.write_bytes(original)
        run('git', '-C', str(root), 'add', '--', 'AGENTS.md')
        if any(digest(root/p) != expected for p, expected in product_hashes.items()):
            raise ValueError('Product files changed')
        if run('git', '-C', str(root), 'status', '--porcelain').strip():
            raise ValueError('Refusal checks left tracked changes')
        if (digest(global_config) if global_config.exists() else None) != global_hash:
            raise ValueError('Global Codex config changed')
        print('PASS: differing instructions/custom hook/custom config/staged paths preserved; global config unchanged')
        # A Git checkout may change EOLs; exercise the installed hook against the checked-out template.
        run('git', '-C', str(root), '-c', 'core.autocrlf=true', 'checkout-index', '--force', '--all')
        if b'\r' in (root/'.AGENTS/templates/pre-commit').read_bytes():
            raise ValueError('Git checkout changed the executable hook template to CRLF')
        run('powershell.exe', '-NoLogo', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
            str(root/'tools/agents/setup-tools.ps1'), '-ConfigOnly')
        guard(root, 'check')
        print('PASS: Git checkout with core.autocrlf=true; LF hook template; setup and guard remain valid')
        check_map_hooks(stage, bundle)
    finally:
        if stage.resolve().parent != temporary_root or not stage.name.startswith('bandastation-agent-test-'):
            raise ValueError('Unexpected temporary cleanup target')
        ordinary(stage)
        def remove_readonly(function, name, exception):
            target = Path(name)
            if not target.resolve().is_relative_to(stage.resolve()):
                raise ValueError('Temporary cleanup path escapes fixture')
            ordinary(target)
            os.chmod(target, stat.S_IWRITE | stat.S_IREAD)
            function(name)
        shutil.rmtree(stage, onerror=remove_readonly)
    print('PASS: portable installer fixture cleanup')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        raise SystemExit(str(error)) from error
