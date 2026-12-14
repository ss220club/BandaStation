#!/usr/bin/env python3
# hooks/install.py
#
# This script is configured by adding `*.hook` and `*.merge` files in the same
# directory. Such files should be `#!/bin/sh` scripts, usually invoking Python.
# This installer will have to be re-run any time a hook or merge file is added
# or removed, but not when they are changed.
#
# Merge drivers will also need a corresponding entry in the `.gitattributes`
# file.

import hashlib
import os
from pathlib import Path
import stat
import re
import pygit2
import shlex


def update_hook(path, command, root, remove):
    # Match the complete file, since a local edit can leave a managed header intact.
    for candidate in (path.parent, path):
        if candidate.is_symlink() or (candidate.exists() and
                getattr(candidate.lstat(), 'st_file_attributes', 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT):
            print('Preserving redirected hook path:', path.name)
            return
    current = path.read_bytes() if path.exists() else None
    tail = f'exec {command} "$@"\n'.encode()
    standalone = b'#!/bin/sh\n' + tail
    hook = standalone
    guard = root / '.AGENTS/templates/pre-commit'
    if path.name == 'pre-commit' and current and guard.is_file():
        template = guard.read_bytes()
        # Installed v2 is the only supported legacy template. Never run mapmerge
        # before the guard, as mapmerge may modify the index and working tree.
        if current == template + tail:
            if remove:
                path.write_bytes(template)
            return
        if current == template or hashlib.sha256(current).hexdigest() == '67ac6d9f01d3365543799b2c0d8d24a742e3f58dd10edcdddb49a59ed2ca3aaa':
            if remove:
                return
            hook = template + tail
        elif current != standalone:
            print('Preserving custom hook:', path.name)
            return
    elif current is not None and current != standalone:
        print('Preserving custom hook:', path.name)
        return
    if remove:
        if current == standalone:
            print('Removing hook:', path.name)
            path.unlink()
        return
    if current != hook:
        print('Installing hook:', path.name)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(hook)
    if os.name != 'nt':
        path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def _find_stuff(target=None):
    repo_dir = pygit2.discover_repository(target or os.getcwd())
    repo = pygit2.Repository(repo_dir)
    # Strips any active worktree to find the hooks directory.
    root_repo_dir = re.sub(r'/.git/worktrees/[^/]+/', '/.git/', repo_dir)
    hooks_dir = os.path.join(root_repo_dir, 'hooks')
    return repo, hooks_dir


def install(target=None, *, remove=False):
    repo, hooks_dir = _find_stuff(target)
    tools_hooks = Path(__file__).parent
    hooks = list(tools_hooks.glob('*.hook'))
    drivers = list(tools_hooks.glob('*.merge'))
    if not remove:
        # Pulling the LF attributes does not rewrite files already checked out.
        tools = tools_hooks.parent
        scripts = [*hooks, *drivers, tools / 'bootstrap/python']
        crlf = [path.relative_to(tools.parent).as_posix() for path in scripts
                if path.is_file() and b'\r\n' in path.read_bytes()]
        if crlf:
            print('Warning: some shells cannot run scripts with CRLF:', ', '.join(crlf))
            print('Save the listed files with LF line endings, preserving local edits.')

    if 'core.hooksPath' in repo.config:
        print('Preserving custom core.hooksPath. Integrate the project hooks manually.')
    else:
        for full_path in hooks:
            relative_path = shlex.quote(os.path.relpath(full_path, repo.workdir).replace('\\', '/'))
            update_hook(Path(hooks_dir) / full_path.stem, relative_path, Path(repo.workdir), remove)

    # Use libgit2 config manipulation to set the merge driver config.
    for full_path in drivers:
        # Merge drivers are documented here: https://git-scm.com/docs/gitattributes
        name = full_path.stem
        # %P: "real" path of the file, should not usually be read or modified
        # %O: ancestor's version
        # %A: current version, and also the output path
        # %B: other branches' version
        # %L: conflict marker size
        relative_path = shlex.quote(os.path.relpath(full_path, repo.workdir).replace('\\', '/'))
        key = f'merge.{name}.driver'
        driver = f'{relative_path} %P %O %A %B %L'
        if key in repo.config:
            if repo.config[key] != driver:
                print('Preserving custom merge driver:', name)
            elif remove and any(entry.name == key and entry.level == pygit2.GIT_CONFIG_LEVEL_LOCAL
                                and entry.value == driver for entry in repo.config):
                print('Removing merge driver:', name)
                del repo.config[key]
        elif not remove:
            print('Installing merge driver:', name)
            repo.config[key] = driver


def main(argv):
    if len(argv) <= 1:
        return install()
    elif argv[1] == '--uninstall':
        return install(remove=True)
    else:
        print("Usage: python -m hooks.install [--uninstall]")
        return 1


if __name__ == '__main__':
    import sys
    exit(main(sys.argv))
