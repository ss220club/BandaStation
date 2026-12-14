'use strict';
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');

// Only pass the selected tool names across the process boundary. A user can
// omit enabled_tools or use a custom subset, comments and quoted table names.
function checkConfiguredTools(root, server, tools) {
  const readNames = `
import json, sys, tomllib
from pathlib import Path
config = tomllib.loads(Path('.codex/config.toml').read_text(encoding='utf-8-sig'))
section = config['mcp_servers']['bandastation-' + sys.argv[1]]
print(json.dumps(section.get('enabled_tools', [])))
`;
  const names = JSON.parse(execFileSync('py', ['-3', '-B', '-X', 'utf8', '-c', readNames, server],
    { cwd: root, encoding: 'utf8', windowsHide: true, timeout: 15000 }));
  assert.ok(Array.isArray(names), 'enabled_tools must be an array');
  for (const name of names)
    assert.ok(tools.some(tool => tool.name === name), 'Configured MCP tool missing: ' + name);
}
module.exports = { checkConfiguredTools };
