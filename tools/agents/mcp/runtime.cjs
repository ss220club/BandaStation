'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { createHash } = require('node:crypto');

// Keep in sync with setup-tools.py. Only files actually installed in the
// shared cache participate, so unrelated worktree changes reuse the runtime.
function runtimePath(name, source = name === 'browser' ? __dirname : path.join(__dirname, name)) {
  if (!process.env.LOCALAPPDATA) throw new Error('LOCALAPPDATA is required.');
  const files = ['package.json', 'package-lock.json'];
  if (name !== 'browser') files.push('index.mjs');
  if (name === 'maps') files.push('worker-runner.py');
  const hash = createHash('sha256');
  for (const file of files)
    hash.update(createHash('sha256').update(fs.readFileSync(path.join(source, file))).digest('hex'));
  return path.join(process.env.LOCALAPPDATA, 'BandaStation/agent-tools/v2', name, hash.digest('hex'));
}
module.exports = { runtimePath };
