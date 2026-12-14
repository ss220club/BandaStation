"""Offline MCP configuration and content-addressed runtime regression checks."""
import importlib.util
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from unittest.mock import patch


AGENTS = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('setup_tools', AGENTS/'setup/setup-tools.py')
setup = importlib.util.module_from_spec(spec)
spec.loader.exec_module(setup)
maps_spec = importlib.util.spec_from_file_location('setup_maps', AGENTS/'setup/setup-maps.py')
maps = importlib.util.module_from_spec(maps_spec)
maps_spec.loader.exec_module(maps)


class SetupTests(unittest.TestCase):
    def setUp(self):
        stage = tempfile.TemporaryDirectory(prefix='bandastation-setup-')
        self.addCleanup(stage.cleanup)
        self.root = Path(stage.name)/'checkout Кириллица'
        self.config = self.root/'.codex/config.toml'
        self.config.parent.mkdir(parents=True)
        self.node = 'C:/Program Files/nodejs/node.exe'
        self.enterContext(patch.dict(os.environ, LOCALAPPDATA=str(Path(stage.name)/'local')))

    def install(self, servers=('browser', 'ripgrep')):
        plan = setup.plan_config(self.root, self.node, servers)
        setup.write_config(self.root, *plan)
        return tomllib.loads(self.config.read_text(encoding='utf-8-sig'))['mcp_servers']

    def test_renderer_keeps_unrecognized_file(self):
        path = Path(os.environ['LOCALAPPDATA'])/'BandaStation/agent-tools/v2/renderer'/maps.RENDERER_SHA256/'dmm-tools.exe'
        path.parent.mkdir(parents=True)
        path.write_bytes(b'unknown renderer')
        with patch.object(maps.urllib.request, 'urlopen', side_effect=AssertionError('unexpected download')):
            with self.assertRaisesRegex(ValueError, 'unrecognized renderer'):
                maps.install_renderer()
        self.assertEqual(path.read_bytes(), b'unknown renderer')

    def test_setup_orders_and_idempotence(self):
        def configure(module, *flags):
            # Use both CLI parsers; keep the unrelated Git installation out of this fixture.
            with patch.object(module, 'ROOT', self.root), patch.object(module, 'run', return_value=''), \
                    patch.object(sys, 'argv', ['setup', '--config-only', *flags]):
                module.main()
            return tomllib.loads(self.config.read_text(encoding='utf-8-sig'))['mcp_servers']

        for maps_first in (True, False):
            with self.subTest(maps_first=maps_first):
                self.config.unlink(missing_ok=True)
                initial = configure(maps if maps_first else setup)
                self.assertEqual(len(initial), 1 if maps_first else 2)
                combined = configure(setup if maps_first else maps)
                self.assertEqual(set(combined), {'bandastation-browser', 'bandastation-ripgrep', 'bandastation-maps'})
                original = self.config.read_bytes()
                configure(setup, '--with-maps')
                configure(setup)
                self.assertEqual(original, self.config.read_bytes())
        self.config.unlink()
        self.assertIn('bandastation-maps', configure(setup, '--with-maps'))

    def test_smoke_checks_only_selected_server(self):
        helper = AGENTS/'tests/mcp-config.cjs'
        script = "require(process.argv[1]).checkConfiguredTools(process.cwd(), 'browser', [{name:'browser_click'}])"
        def verify(names):
            self.config.write_text('[mcp_servers."bandastation-browser"]\n' + names +
                                   '\n[mcp_servers.extra]\nenabled_tools = ["unrelated"]\n', encoding='utf-8-sig')
            return subprocess.run(['node', '-e', script, str(helper)], cwd=self.root, capture_output=True)

        for known in ('', 'enabled_tools = [\'browser_click\'] # "comment"'):
            result = verify(known)
            self.assertEqual(result.returncode, 0, result.stderr)
        failure = verify('enabled_tools = ["unknown"]')
        self.assertNotEqual(failure.returncode, 0)
        self.assertIn(b'Configured MCP tool missing: unknown', failure.stderr)

    def test_custom_values_and_relocation(self):
        custom = b'\xef\xbb\xbf# custom\r\n[mcp_servers.extra]\r\ncommand = "other"\r\n'
        self.config.write_bytes(custom)
        self.install()
        data = self.config.read_bytes().replace(b'enabled = true', b'enabled = false # local')
        tail = b'\r\n[mcp_servers.bandastation-ripgrep.env]\r\nFOO = "retained"\r\n'
        self.config.write_bytes(data+tail)
        self.install(('maps',))
        self.assertTrue(self.config.read_bytes().startswith(data+tail))
        self.config.write_bytes(self.config.read_bytes().replace(self.root.as_posix().encode(), b'E:/old'))
        self.node = 'D:/new/node.exe'
        servers = self.install(('browser', 'ripgrep', 'maps'))
        for name in ('bandastation-browser', 'bandastation-ripgrep', 'bandastation-maps'):
            self.assertEqual(servers[name]['cwd'], self.root.as_posix())
            self.assertEqual(servers[name]['command'], self.node)
            self.assertTrue(servers[name]['args'][0].startswith(self.root.as_posix()+'/'))
        self.assertFalse(servers['bandastation-browser']['enabled'])
        self.assertTrue(self.config.read_bytes().startswith(custom))
        self.assertIn(tail, self.config.read_bytes())

    def test_conflicts_and_concurrent_edit(self):
        self.install()
        generated = self.config.read_bytes()
        self.config.write_bytes(generated.replace(b'playwright-mcp.cjs', b'custom.cjs'))
        original = self.config.read_bytes()
        with self.assertRaisesRegex(ValueError, 'conflicting bandastation-browser'):
            self.install()
        self.assertEqual(self.config.read_bytes(), original)
        self.config.write_bytes(generated)
        plan = setup.plan_config(self.root, self.node, ('maps',))
        self.config.write_bytes(generated+b'# local\n')
        with self.assertRaisesRegex(ValueError, 'changed during setup'):
            setup.write_config(self.root, *plan)
        self.assertEqual(self.config.read_bytes(), generated+b'# local\n')

    def test_worktree_cache_isolation(self):
        seed = self.root/'seed'
        package = seed/'node_modules/example/package.json'
        package.parent.mkdir(parents=True)
        package.write_text('{"version":"1.0.0"}')
        lock = seed/'package-lock.json'
        lock.write_text('{"packages":{"node_modules/example":{"version":"1.0.0"}}}')
        for name in ('browser', 'ripgrep', 'maps'):
            with self.subTest(name=name):
                source = self.root/name
                source.mkdir()
                for file in setup.runtime_files(name):
                    (source/file).write_text('{}')
                shutil.copyfile(lock, source/lock.name)
                first = setup.runtime_path(name, source)
                setup.install_runtime(name, source, seed, False)
                changed = {'browser': 'package-lock.json', 'ripgrep': 'index.mjs', 'maps': 'worker-runner.py'}[name]
                original = (source/changed).read_bytes()
                (source/changed).write_bytes(original+b'\n')
                second = setup.runtime_path(name, source)
                self.assertNotEqual(first, second)
                setup.install_runtime(name, source, seed, False)
                self.assertEqual((first/changed).read_bytes(), original)
                self.assertEqual((second/changed).read_bytes(), original+b'\n')
                result = subprocess.check_output([
                    'node', '-e', 'console.log(require(process.argv[1]).runtimePath(process.argv[2],process.argv[3]))',
                    str(AGENTS/'mcp/runtime.cjs'), name, str(source)], encoding='utf-8')
                self.assertEqual(Path(result.strip()), second)


if __name__ == '__main__':
    unittest.main(buffer=True)
