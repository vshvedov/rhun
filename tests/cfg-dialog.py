#!/usr/bin/env python3
"""The Run/Debug Configurations dialog (cfgdialog.s): it edits PROJECT/.rhun/launch.ini, the configurations
grouped by debugger at the left and the selected one's form at the right, keeping the keys and comments
the form does not show. Uses the fake debugger extension (tests/dap/exts)."""
import unittest
import debughost

STEP, ACTIVE = 69, 197
BFAILS, VARADD, VAR = 198, 201, 202     # cfgdialog.s CP_*
INI = ('# my launch configurations\n'
       '[Run]\ntype = fake\nprogram = scenario.json\ncustom = keep me\nenv.A = 1\n\n'
       '[Other]\ntype = fake\nmode = test\nprogram = other.json\n')


class CfgDialog(debughost.DebugHost):
    def dialog(self, out):
        parts = {int(l.split()[1]): tuple(int(v) for v in l.split()[2:6]) for l in out if l.startswith('part ')}
        fields = [l for l in out if l.startswith('field ')]
        return parts, fields

    def click(self, rect):
        x, y, w, h = rect
        return 'click %d %d' % (x + w // 2, y + h // 2)

    def opened(self, extra=(), text=INI):
        self.scenario()
        self.launch_ini(text)
        return self.run_editor(['cmd debug_edit_configurations', 'wait 200', *extra, 'print-cfg-dialog'])

    def ini(self):
        return (self.proj / '.rhun/launch.ini').read_text()

    def test_opens_with_the_configurations_and_the_form(self):
        out = self.opened()
        self.assertIn('cfgdialog open=1 sel=0 focus=0 n=2 dirty=0', out)
        self.assertIn('config 0 name=Run type=fake', out)
        self.assertIn('config 1 name=Other type=fake', out)
        _, fields = self.dialog(out)
        self.assertIn('field 0 key= kind=0 option=0 text=Run', fields)
        self.assertIn('field 1 key=program kind=1 option=0 text=scenario.json', fields)
        self.assertIn('field 4 key= kind=5 option=0 text=', fields)                 # the environment: a table
        self.assertIn('var 0 A=1', out)
        self.assertIn('field 5 key=envFile kind=1 option=0 text=', fields)          # always shown
        self.assertIn('field 6 key=logFile kind=1 option=0 text=', fields)
        self.assertIn('field 7 key=before kind=4 option=0 text=', fields)          # step lists
        self.assertIn('field 8 key=after kind=4 option=0 text=', fields)
        self.assertIn('field 9 key=custom kind=1 option=1 text=keep me', fields)    # a key it does not know

    def test_apply_writes_the_fields_and_keeps_the_rest(self):
        parts, _ = self.dialog(self.opened())
        self.opened([self.click(parts[21]), 'key ctrl+a', 'type app.json', 'wait 50',
                     self.click(parts[VAR + 1]), 'key ctrl+a', 'type 2', 'wait 50',      # A's value
                     self.click(parts[VARADD]), 'wait 50', 'type B', 'key Tab', 'type 3', 'wait 50',
                     self.click(parts[12]), 'wait 100'])
        ini = self.ini()
        self.assertTrue(ini.startswith('# my launch configurations\n[Run]\n'), ini)
        self.assertIn('program = app.json\n', ini)
        self.assertIn('custom = keep me\n', ini)
        self.assertIn('env.A = 2\nenv.B = 3\n', ini)
        self.assertNotIn('env.A = 1', ini)
        self.assertIn('\n\n[Other]\ntype = fake\nmode = test\nprogram = other.json\n', ini)

    def test_cancel_drops_the_changes(self):
        parts, _ = self.dialog(self.opened())
        out = self.opened([self.click(parts[21]), 'key ctrl+a', 'type nope.json', 'wait 50', 'key Escape', 'wait 50'])
        self.assertIn('cfgdialog open=0', ' '.join(out))
        self.assertEqual(self.ini(), INI)

    def test_add_from_a_template_remove_and_copy(self):
        out = self.opened(['cmd debug_new_configuration', 'wait 200', 'menu-pick Fake Debugger: Fake attach', 'wait 200'])
        self.assertIn('config 2 name=Fake attach type=fake', out)
        self.assertTrue([l for l in out if l.startswith('cfgdialog open=1 sel=2 focus=1 n=3 dirty=1')], out)
        parts, _ = self.dialog(out)
        out = self.opened(['cmd debug_new_configuration', 'wait 200', 'menu-pick Fake Debugger: Fake attach', 'wait 200',
                           self.click(parts[3]), 'wait 100',                   # Copy
                           self.click(parts[11]), 'wait 100'])                 # OK
        ini = self.ini()
        self.assertIn('[Fake attach]\ntype = fake\nrequest = attach\n', ini)
        self.assertIn('[Fake attach (2)]\ntype = fake\nrequest = attach\n', ini)
        # Remove: the selected one goes
        parts, _ = self.dialog(self.opened())
        self.opened([self.click(parts[2]), 'wait 100', self.click(parts[11]), 'wait 100'])
        self.assertNotIn('[Run]', self.ini())
        self.assertIn('[Other]', self.ini())

    def test_env_file_and_tasks_are_written(self):
        parts, _ = self.dialog(self.opened())
        self.opened([self.click(parts[25]), 'type ${project}/.env', 'wait 50', self.click(parts[11]), 'wait 100'])
        ini = self.ini()
        self.assertIn('envFile = ${project}/.env\n', ini)
        self.assertNotIn('before =', ini)            # left empty: no line
        self.assertNotIn('after =', ini)

    TASKS = ('[Run]\ntype = fake\nprogram = scenario.json\nbefore = build\n\n'
             '[build]\ntask = shell\ncommand = make\n\n'
             '[seed]\ntask = python\ncommand = seed.py\n')

    def test_step_list_add_reorder_remove(self):
        parts, _ = self.dialog(self.opened(text=self.TASKS))
        add_before, step = parts[67], lambda i, j: parts.get(69 + i * 4 + j)
        out = self.opened([self.click(add_before), 'wait 100', 'print-menu'], text=self.TASKS)
        menu = [l.strip() for l in out]
        self.assertIn('build', menu)
        self.assertIn('seed', menu)
        self.assertIn('New task\u2026', menu)
        self.assertIn('config 1 name=build type=task', out)            # the Tasks group
        out = self.opened([self.click(add_before), 'wait 100', 'menu-pick seed', 'wait 100'], text=self.TASKS)
        self.assertIn('field 7 key=before kind=4 option=0 text=build | seed', out)
        parts, _ = self.dialog(out)
        # seed earlier, then build out of the list
        self.opened([self.click(add_before), 'wait 100', 'menu-pick seed', 'wait 100',
                     self.click(parts[69 + 4 + 1]), 'wait 100',
                     self.click(parts[69 + 4 + 3]), 'wait 100',
                     self.click(parts[11]), 'wait 100'], text=self.TASKS)
        self.assertIn('[Run]\ntype = fake\nprogram = scenario.json\nbefore = seed\n', self.ini())

    def test_task_form_and_new_task(self):
        parts, _ = self.dialog(self.opened(text=self.TASKS))
        # a click on a step opens its task: its form, Shell Node Python
        out = self.opened([self.click(parts[69]), 'wait 100'], text=self.TASKS)
        self.assertTrue([l for l in out if l.startswith('cfgdialog open=1 sel=1 ')], out)
        _, fields = self.dialog(out)
        self.assertIn('field 1 key=command kind=1 option=0 text=make', fields)
        self.assertIn('field 2 key=args kind=1 option=0 text=', fields)
        self.assertIn('field 3 key=cwd kind=1 option=0 text=', fields)
        self.assertIn('field 4 key= kind=5 option=0 text=', fields)
        self.assertEqual(len(fields), 5)
        tparts, _ = self.dialog(out)
        self.opened([self.click(parts[69]), 'wait 100', self.click(tparts[65]), 'wait 100',
                     self.click(parts[11]), 'wait 100'], text=self.TASKS)
        self.assertIn('[build]\ntask = node\ncommand = make\n', self.ini())
        # New task... from After session (the form scrolled to it): a shell task, named in the list
        x, y, w, h = parts[20]
        down = ['move %d %d' % (x + w // 2, y + 200), 'scroll 2000', 'wait 100']
        sparts, _ = self.dialog(self.opened(down, text=self.TASKS))
        self.assertLess(sparts[68][1], parts[68][1])                     # it scrolled
        self.opened(down + [self.click(sparts[68]), 'wait 100', 'menu-pick New task\u2026', 'wait 100',
                            self.click(parts[11]), 'wait 100'], text=self.TASKS)
        ini = self.ini()
        self.assertIn('before = build\nafter = New task\n', ini)
        self.assertIn('[New task]\ntask = shell\n', ini)

    def test_sort_by_name(self):
        parts, _ = self.dialog(self.opened())
        out = self.opened([self.click(parts[18]), 'wait 100', self.click(parts[11]), 'wait 100'])
        ini = self.ini()
        self.assertLess(ini.index('[Other]'), ini.index('[Run]'))
        self.assertTrue(ini.startswith('# my launch configurations\n[Other]\n'), ini)

    def test_checkbox_and_attach(self):
        out = self.opened(text=INI.replace('custom = keep me', 'stopOnEntry = yes'))
        _, fields = self.dialog(out)
        self.assertTrue([f for f in fields if 'key=stopOnEntry kind=2 option=1' in f], fields)
        parts, _ = self.dialog(out)
        self.opened([self.click(parts[8]), 'wait 100', self.click(parts[11]), 'wait 100'])
        self.assertIn('[Run]\ntype = fake\nprogram = scenario.json\ncustom = keep me\nenv.A = 1\nrequest = attach\n',
                      self.ini())

    def test_if_a_before_step_fails(self):
        parts, _ = self.dialog(self.opened(text=self.TASKS))
        self.assertIn(BFAILS + 1, parts)                     # beside Add task once there is a step
        self.opened([self.click(parts[BFAILS + 1]), 'wait 100', self.click(parts[11]), 'wait 100'], text=self.TASKS)
        self.assertIn('before = build\nbeforeFails = stop\n', self.ini())

    def test_environment_its_variables_and_active(self):
        out = self.opened(['cmd debug_new_configuration', 'wait 200', 'print-menu'])
        self.assertIn('Environment (variables, as Postman\'s)', [l.strip() for l in out])
        NEWENV = ['cmd debug_new_configuration', 'wait 200', "menu-pick Environment (variables, as Postman's)", 'wait 100']
        out = self.opened(NEWENV)
        self.assertIn('config 2 name=env: New environment type=environment', out)
        _, fields = self.dialog(out)
        self.assertIn('field 0 key= kind=0 option=0 text=New environment', fields)   # without "env: "
        self.assertIn('field 1 key= kind=5 option=0 text=', fields)
        eparts, _ = self.dialog(out)
        self.opened(NEWENV + ['key ctrl+a', 'type Local', self.click(eparts[VARADD]), 'wait 50',
                              'type API_URL', 'key Tab', 'type http://x', 'wait 50',
                              self.click(eparts[ACTIVE]), 'wait 100', self.click(eparts[11]), 'wait 100'])
        self.assertIn('[env: Local]\nAPI_URL = http://x\n', self.ini())
        # the active one's variables: ${API_URL} in a configuration
        self.launch_ini(self.ini().replace('custom = keep me', 'url = ${API_URL}'))
        self.run_editor(['debug-start Run', 'dialog yes', 'wait-debug ended'])
        self.assertEqual(self.args_sent()['url'], 'http://x')
        self.assertEqual(self.args_sent()['env']['API_URL'], 'http://x')

if __name__ == '__main__':
    unittest.main()
