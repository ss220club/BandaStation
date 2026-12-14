"""Verify optional maps migration advice without installing any dependencies."""
from contextlib import redirect_stdout
from io import StringIO
import os
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch

from test_setup import AGENTS, setup


class MapsMigrationTests(unittest.TestCase):
    def setUp(self):
        stage = self.enterContext(tempfile.TemporaryDirectory(prefix='bandastation-upgrade-'))
        self.root = Path(stage)/'checkout'
        self.enterContext(patch.dict(os.environ, LOCALAPPDATA=str(Path(stage)/'local')))
        self.enterContext(patch.object(setup, 'ROOT', self.root))
        self.enterContext(patch.object(setup.shutil, 'which', return_value='C:/node/node.exe'))
        self.enterContext(patch.object(setup, 'run', return_value=''))
        self.installs = self.enterContext(patch.object(setup, 'install_runtime'))
        source = self.root/'tools/agents/mcp/maps'
        shutil.copytree(AGENTS/'mcp/maps', source)
        templates = self.root/'.AGENTS/templates'
        templates.mkdir(parents=True)
        shutil.copyfile(AGENTS.parents[1]/'.AGENTS/templates/codex.toml', templates/'codex.toml')
        self.cache = setup.runtime_path('maps', source)
        self.config = self.root/'.codex/config.toml'
        self.config.parent.mkdir()
        self.maps = setup.plan_config(self.root, 'C:/node/node.exe', ('maps',))[1]

    def configure(self, config, *flags):
        self.config.write_bytes(config)
        self.installs.reset_mock()
        with patch.object(sys, 'argv', ['setup-tools', *flags]), redirect_stdout(StringIO()) as output:
            setup.main()
        self.assertTrue(self.config.read_bytes().startswith(config))
        self.assertNotIn('maps', [call.args[0] for call in self.installs.call_args_list])
        return output.getvalue()

    def test_existing_maps_need_explicit_upgrade(self):
        advice = self.configure(self.maps)
        self.assertIn('setup-tools.ps1 -WithMaps', advice)
        self.assertIn('setup-maps.ps1', advice)
        self.assertFalse(self.cache.exists())
        self.assertNotIn('-WithMaps', self.configure(self.maps, '--config-only'))
        shutil.copytree(AGENTS/'mcp/maps', self.cache)
        (self.cache/'.installed-lock.sha256').touch()
        self.assertIn('-WithMaps', self.configure(self.maps))
        sdk = self.cache/'node_modules/@modelcontextprotocol/sdk/package.json'
        sdk.parent.mkdir(parents=True)
        sdk.write_text('{}')
        self.assertNotIn('-WithMaps', self.configure(self.maps))
        moved = self.maps.replace(self.root.as_posix().encode(), b'D:/old')
        self.assertIn('-WithMaps', self.configure(moved))
        self.assertIn('-WithMaps', self.configure(self.maps.replace(b'C:/node/', b'D:/node/')))

    def test_skip_missing_disabled_and_custom_maps(self):
        for config in (b'', self.maps.replace(b'enabled = true', b'enabled = false'),
                       self.maps.replace(b'maps-mcp.cjs', b'other.cjs'), self.maps+b'custom = true\n'):
            with self.subTest(config=config):
                self.assertNotIn('-WithMaps', self.configure(config))


if __name__ == '__main__':
    unittest.main()
