#!/usr/bin/env python3
"""Auto save writes a debounced copy after typing and on focus loss, without changing Ctrl+S.

Only text files with a path are written: read-only, disk-changed and untitled documents keep their
edits. A quiet auto save must not toast, while an ordinary Save still says "Saved".
"""
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
EXE = Path(os.environ.get('RHUN_TEST_EXE', ROOT / 'build/rhun')).resolve()


class AutoSave(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(prefix='rhun-auto-save-')
        self.home = Path(self.tmp.name).resolve()
        self.proj = self.home / 'proj'
        self.proj.mkdir()
        self.file = self.proj / 'note.txt'
        self.file.write_bytes(b'hello\n')
        self.config = self.home / 'config/rhun/config'
        self.config.parent.mkdir(parents=True)
        self.env = dict(os.environ, HOME=self.home.as_posix(),
                        XDG_CONFIG_HOME=(self.home / 'config').as_posix(),
                        XDG_STATE_HOME=(self.home / 'state').as_posix())

    def tearDown(self):
        for path in self.proj.rglob('*'):
            try:
                os.chmod(path, 0o644)
            except OSError:
                pass
        for _ in range(50):
            try:
                self.tmp.cleanup()
                return
            except OSError:
                time.sleep(.1)
        self.tmp.cleanup()

    def configure(self, auto=None, delay=None, focus=None, extra=''):
        files = ['restore_session = false', 'restore_project = false']
        if auto is not None:
            files.append('auto_save = ' + auto)
        if delay is not None:
            files.append('auto_save_delay = ' + delay)
        if focus is not None:
            files.append('auto_save_on_focus = ' + focus)
        text = ('[editor]\ncursor_blink = false\n[files]\n' +
                ''.join(line + '\n' for line in files) + extra +
                '[updates]\ncheck = false\n[git]\nenabled = false\n')
        self.config.write_text(text, encoding='utf-8')

    def run_editor(self, actions, paths=None, empty=False):
        script = self.home / 'actions.rsc'
        script.write_text('\n'.join(['wait 100', *actions, 'cmd reload_file', 'quit']) + '\n',
                          encoding='utf-8')
        args = [str(EXE)]
        if empty:
            args.append('--empty')
        else:
            args += [p.as_posix() for p in (paths or [self.file])]
        args += ['--headless', '1000x700', '--scale', '1', '--script', script.as_posix()]
        result = subprocess.run(args, env=self.env, capture_output=True, timeout=30)
        self.assertEqual(result.returncode, 0, result.stderr.decode('utf-8', errors='replace'))
        output = result.stdout.decode('utf-8', errors='replace')
        self.assertNotIn('unknown command', output)
        return output.splitlines()

    def states(self, out):
        return [line for line in out if line.startswith('tabs=')]

    def dirty(self, out):
        state = self.states(out)[-1]
        return dict(part.split('=', 1) for part in state.split() if '=' in part)['dirty']

    def toast(self, out):
        return [line for line in out if line.startswith('toast=')][-1]

    def test_off_by_default(self):
        self.configure()
        out = self.run_editor(['type x', 'wait 600', 'print-state'])
        self.assertEqual(self.dirty(out), '1', out)
        self.assertEqual(self.file.read_bytes(), b'hello\n')

    def test_saves_after_the_delay(self):
        self.configure(auto='true', delay='250', focus='false')
        out = self.run_editor(['type x', 'wait 700', 'print-state', 'print-toast'])
        self.assertEqual(self.dirty(out), '0', out)
        self.assertEqual(self.toast(out), 'toast=', out)
        self.assertEqual(self.file.read_bytes(), b'xhello\n')

    def test_does_not_save_before_the_delay(self):
        self.configure(auto='true', delay='30000', focus='false')
        out = self.run_editor(['type x', 'wait 250', 'print-state'])
        self.assertEqual(self.dirty(out), '1', out)
        self.assertEqual(self.file.read_bytes(), b'hello\n')

    def test_window_focus_loss_saves_at_once(self):
        self.configure(auto='true', delay='30000', focus='true')
        out = self.run_editor(['type x', 'focus out', 'wait 150', 'print-state'])
        self.assertEqual(self.dirty(out), '0', out)
        self.assertEqual(self.file.read_bytes(), b'xhello\n')

    def test_editor_focus_loss_saves_at_once(self):
        self.configure(auto='true', delay='30000', focus='true')
        out = self.run_editor(['type x', 'cmd toggle_terminal', 'wait 250', 'print-state'])
        self.assertEqual(self.dirty(out), '0', out)
        self.assertEqual(self.file.read_bytes(), b'xhello\n')

    @unittest.skipIf(hasattr(os, 'geteuid') and os.geteuid() == 0, 'root may write any file')
    def test_read_only_is_skipped_without_a_question(self):
        os.chmod(self.file, 0o444)
        self.configure(auto='true', delay='250', focus='true')
        out = self.run_editor(['type x', 'wait 600', 'focus out', 'wait 150',
                               'print-state', 'print-toast'])
        self.assertEqual(self.dirty(out), '1', out)
        self.assertNotIn('focus=5', out, out)
        self.assertEqual(self.toast(out), 'toast=', out)
        self.assertEqual(self.file.read_bytes(), b'hello\n')

    def test_untitled_document_is_skipped(self):
        self.configure(auto='true', delay='250', focus='true')
        out = self.run_editor(['cmd new_file', 'type x', 'wait 600', 'focus out',
                               'wait 150', 'print-state'], empty=True)
        self.assertEqual(self.dirty(out), '1', out)

    def test_quiet_auto_save_leaves_manual_save_talking(self):
        self.configure(auto='true', delay='250', focus='false',
                       extra='format_on_save = true\n')
        out = self.run_editor(['type x', 'wait 700', 'print-toast',
                               'cmd save', 'wait 150', 'print-toast'])
        toasts = [line for line in out if line.startswith('toast=')]
        self.assertEqual(toasts, ['toast=', 'toast=Saved'], out)
        self.assertEqual(self.file.read_bytes(), b'xhello\n')


if __name__ == '__main__':
    unittest.main()
