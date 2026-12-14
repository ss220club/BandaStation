"""Merge project MCP launch paths without serializing the user's TOML."""
from __future__ import annotations

import json
from pathlib import Path
import re
import tomllib
from uuid import uuid4

from toolkit import ROOT, ordinary


def _update_paths(text: str, name: str, current: dict, desired: dict) -> str:
    # Only the three machine-specific keys belong to setup in an existing table.
    # Validate the old checkout/launcher pair before relocating an installation.
    error = ValueError('Custom .codex/config.toml is preserved: conflicting '+name+' launcher')
    if not isinstance(current, dict):
        raise error
    cwd, command = current.get('cwd'), current.get('command')
    launcher = desired['args'][0].removeprefix(desired['cwd'])
    if (not isinstance(cwd, str) or not cwd or current.get('args') != [cwd+launcher]
            or not isinstance(command, str) or Path(command).name.lower() not in ('node.exe', 'node')):
        raise error
    changes = {key: desired[key] for key in ('command', 'args', 'cwd') if current[key] != desired[key]}
    if not changes:
        return text

    # Replace only plain generated values. Leave comments, nested tables and
    # overrides (including disabled servers and custom tool lists) untouched.
    expected = tomllib.loads(text)
    expected['mcp_servers'][name].update(changes)
    header = '[mcp_servers.'+name+']'
    start = text.find(header)
    if start < 0:
        raise error
    section = text[start:]
    for key, value in changes.items():
        old = json.dumps(current[key], ensure_ascii=False)
        new = json.dumps(value, ensure_ascii=False)
        pattern = rf'(?m)^([ \t]*{key}[ \t]*=[ \t]*){re.escape(old)}(?=[ \t]*(?:#.*)?\r?$)'
        section, count = re.subn(pattern, lambda match: match[1]+new, section, count=1)
        if not count:
            raise error
    result = text[:start]+section
    if tomllib.loads(result) != expected:
        raise error
    return result


def plan_config(root: Path, node: str, servers=('browser', 'ripgrep')) -> tuple[bytes | None, bytes]:
    """Validate before installation, including when root is a portable bundle destination."""
    config = root/'.codex/config.toml'
    ordinary(config)
    original = config.read_bytes() if config.exists() else None
    encoding = 'utf-8-sig' if original and original.startswith(b'\xef\xbb\xbf') else 'utf-8'
    text = (original or b'').decode(encoding)
    newline = '\r\n' if '\r\n' in text else '\n'
    template = (ROOT/'.AGENTS/templates/codex.toml').read_text(encoding='utf-8-sig')
    token = lambda path: json.dumps(Path(path).as_posix(), ensure_ascii=False)[1:-1]
    template = template.replace('{{WORKSPACE}}', token(root)).replace('{{NODE}}', token(node))
    sections = re.split(r'(?m)(?=^\[mcp_servers\.)', template)
    if not text:
        text = sections[0].rstrip().replace('\n', newline)+newline
    existing = tomllib.loads(text).get('mcp_servers', {})
    if not isinstance(existing, dict):
        raise ValueError('Custom .codex/config.toml is preserved: expected an mcp_servers table')
    for server in servers:
        name = 'bandastation-'+server
        section = next((part for part in sections if part.startswith('[mcp_servers.'+name+']')), None)
        if not section:
            raise ValueError('Missing MCP template section: '+name)
        if name in existing:
            desired = tomllib.loads(section)['mcp_servers'][name]
            text = _update_paths(text, name, existing[name], desired)
        else:
            if not text.endswith(newline):
                text += newline
            text += newline+section.rstrip().replace('\n', newline)+newline
    tomllib.loads(text)
    return original, text.encode(encoding)


def write_config(root: Path, original: bytes | None, rendered: bytes) -> None:
    if rendered == original:
        return
    config = root/'.codex/config.toml'
    ordinary(config)
    config.parent.mkdir(parents=True, exist_ok=True)
    temporary = config.with_name('config-'+uuid4().hex+'.tmp')
    try:
        with temporary.open('xb') as stream:
            stream.write(rendered)
        if (config.read_bytes() if config.exists() else None) != original:
            raise ValueError('Checkout config changed during setup; local edits preserved, rerun setup')
        temporary.replace(config)
    finally:
        temporary.unlink(missing_ok=True)
