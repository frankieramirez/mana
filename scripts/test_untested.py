#!/usr/bin/env python3
"""Fixtures for skills/trial/scripts/untested.sh against a fake gh that stores pull request bodies."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parent.parent / 'skills/trial/scripts/untested.sh'

# Serves the two REST endpoints the script uses. With jq on PATH it runs the script's own filter.
GH = r'''#!/usr/bin/env python3
import json, os, pathlib, re, shutil, subprocess, sys
root = pathlib.Path(os.environ['UNTESTED_FIXTURE'])
args = sys.argv[1:]
with (root / 'calls.log').open('a') as log:
    log.write(json.dumps(args) + '\n')
if args[:1] != ['api']:
    sys.exit('refused: only gh api with REST endpoints works here')
store = json.loads((root / 'prs.json').read_text())
path = next(a for a in args if a.startswith('repos/'))
query = args[args.index('--jq') + 1]
def answer(data, plain):
    if shutil.which('jq'):
        sys.exit(subprocess.run(['jq', '-r', query], input=json.dumps(data).encode()).returncode)
    sys.stdout.buffer.write(plain.encode()); sys.exit(0)
if any(a.startswith('repos/' + os.environ.get('UNTESTED_MISSING', ' ')) for a in args):
    sys.exit('gh: Not Found (HTTP 404)')
page = re.match(r'repos/([^/]+/[^/]+)/pulls\?state=(\w+)&.*per_page=(\d+)&page=(\d+)$', path)
if page:
    rows = [p for p in store.get(page[1], []) if page[2] == 'all' or p['state'] == page[2]]
    rows.sort(key=lambda p: p['updated_at'], reverse=True)
    size, number = int(page[3]), int(page[4])
    rows = rows[(number - 1) * size:number * size]
    clean = lambda s, bad: ''.join(c for c in s if c not in bad)
    answer(rows, ''.join('\x1e%d\t%s\t%s\t%s\t%s\t%s\n%s\n' % (
        p['number'], p['updated_at'], p['merged_at'] or '', p['state'], p['user']['login'],
        re.sub(r'[\t\r\n]', ' ', p['title']), clean(p['body'] or '', '\r\x1e')) for p in rows))
one = re.match(r'repos/([^/]+/[^/]+)/pulls/(\d+)$', path)
found = [p for p in store.get(one[1], []) if p['number'] == int(one[2])]
if not found:
    sys.exit('gh: Not Found (HTTP 404)')
if 'PATCH' in args:
    if os.environ.get('UNTESTED_DENY'):
        sys.exit('gh: Resource not accessible by integration (HTTP 403)')
    field = args[args.index('-F') + 1]
    if not os.environ.get('UNTESTED_IGNORE'):
        found[0]['body'] = open(field[len('body=@'):], newline='').read()
        (root / 'prs.json').write_text(json.dumps(store))
answer(found[0], (found[0]['body'] or '') + '\n')
'''


def pull(number, body, merged='2026-12-20', title=None, state='closed', login='dana', updated=None):
    return {'number': number, 'title': title or 'Change %d' % number, 'state': state, 'body': body,
            'updated_at': (updated or merged or '2026-12-21') + 'T10:00:00Z',
            'merged_at': merged and merged + 'T10:00:00Z', 'user': {'login': login}}


class Untested(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix='untested-'))
        self.addCleanup(shutil.rmtree, self.root)
        (self.root / 'bin').mkdir()
        (self.root / 'bin/gh').write_text(GH)
        (self.root / 'bin/gh').chmod(0o700)
        self.repo = self.root / 'repo'
        self.repo.mkdir()
        self.git('init', '-q')
        self.git('remote', 'add', 'origin', 'git@github.com:acme/widget.git')

    def git(self, *args):
        subprocess.run(['git', *args], cwd=self.repo, check=True)

    def store(self, *prs, **others):
        data = {'acme/widget': list(prs)}
        data.update({name.replace('__', '/'): rows for name, rows in others.items()})
        (self.root / 'prs.json').write_text(json.dumps(data))

    def body(self, number, repo='acme/widget'):
        return next(p for p in json.loads((self.root / 'prs.json').read_text())[repo] if p['number'] == number)['body']

    def run_script(self, *args, code=0, **env):
        clean = {k: v for k, v in os.environ.items() if not k.startswith('BASH_FUNC_') and k != 'BASH_ENV'}
        clean.update(PATH='%s:%s' % (self.root / 'bin', os.environ['PATH']), UNTESTED_FIXTURE=str(self.root), **env)
        done = subprocess.run(['bash', str(SCRIPT), *args], cwd=self.repo, env=clean, text=True, capture_output=True)
        self.assertEqual(done.returncode, code, (args, done.stdout, done.stderr))
        return done.stdout if code == 0 else done.stderr

    def rows(self, *args):
        return [line.split('\t') for line in self.run_script(*args, '--since', '2026-12-01').splitlines()]

    def test_list_groups_by_place_and_ignores_everything_outside_the_section(self):
        self.store(
            pull(1, '- [ ] **iPhone**: Before the section.\n\n## Not tested yet\n\n'
                    '- [ ] **iPhone**: Open the widget. It updates.\n- [x] **iPhone**: Done already.\n'
                    '- [ ] **Home server**: Restart it.\n  The page reconnects.\n\n## Notes\n\n- [ ] **iPhone**: After it.\n'),
            pull(2, '```markdown\n## Not tested yet\n\n- [ ] **iPhone**: An example.\n```\n'),
            pull(3, '### Not tested yet:\r\n\r\n* [ ] **iphone:** Turn the phone.\r\n- no place here\r\n\r\nCloses #9\r\n'),
            pull(4, '## Not tested yet\n\n- [ ] **iPhone**: Never merged.\n', merged=None),
            pull(5, '## Not tested yet\n\n- [ ] **iPhone**: Too old.\n', merged='2026-11-01', updated='2026-12-22'),
            pull(6, None))
        rows = self.rows('list')
        self.assertEqual([r[1:] for r in rows if r[0] == 'place'],
                         [['iPhone', '2'], ['Home server', '1'], ['unplaced', '1']])
        self.assertEqual([r[4] for r in rows if r[0] == 'item'],
                         ['Open the widget. It updates.', 'Turn the phone.', 'Restart it. The page reconnects.', 'no place here'])
        self.assertEqual(rows[-1], ['total', '4', '4', '2026-12-01'])
        self.assertTrue(rows[1][1].startswith('acme/widget#1/'))
        self.assertEqual(rows[1][2:4], ['2026-12-20', 'Change 1'])

    def test_list_filters_place_and_reads_open_and_other_repositories(self):
        line = '## Not checked\n\n- [ ] **%s**: %s\n'
        self.store(pull(1, line % ('iPhone', 'One.')), pull(2, line % ('Watch', 'Two.')),
                   pull(3, line % ('iPhone', 'Three.'), merged=None, state='open'),
                   acme__other=[pull(1, line % ('IPHONE', 'Four.'))])
        rows = self.rows('list', '--place', 'iphone', '--open', '--repo', 'acme/widget', '--repo', 'acme/other')
        self.assertEqual([(r[1].split('/')[1], r[2], r[4]) for r in rows if r[0] == 'item'],
                         [('widget#3', 'open', 'Three.'), ('widget#1', '2026-12-20', 'One.'), ('other#1', '2026-12-20', 'Four.')])

    def test_named_repositories_are_read_along_with_the_current_one(self):
        line = '## Not tested yet\n\n- [ ] **iPhone**: %s\n'
        self.store(pull(1, line % 'One.'), acme__other=[pull(1, line % 'Two.')])
        ids = [r[1].rsplit('/', 1)[0] for r in self.rows('list', '--repo', 'acme/other') if r[0] == 'item']
        self.assertEqual(ids, ['acme/widget#1', 'acme/other#1'])
        self.assertIn('cannot read acme/gone', self.run_script('list', '--repo', 'acme/gone', code=1, UNTESTED_MISSING='acme/gone'))
        self.assertIn('OWNER/REPO#42', self.run_script('add', '1', '--repo', 'acme/other', '--place', 'iPhone', '--text', 'X', code=1))
        self.git('remote', 'remove', 'origin')
        self.assertEqual(self.rows('list', '--repo', 'acme/other')[-1][1], '1')

    def test_an_indented_checkbox_is_a_line_and_an_indented_bullet_is_detail(self):
        self.store(pull(1, '## Not tested yet\n\n- [ ] **iPhone**: One.\n  - [ ] **iPhone**: Two.\n'
                           '    - in landscape\n\t* [x] **iPhone**: Three.\n'))
        rows = [r for r in self.rows('list') if r[0] == 'item']
        self.assertEqual([r[4] for r in rows], ['One.', 'Two. - in landscape'])
        self.run_script('close', rows[1][1], 'passed')
        self.assertRegex(self.body(1), r'(?m)^- \[ \] \*\*iPhone\*\*: One\.\n  - \[x\] \*\*iPhone\*\*: Two\. \(Passed [0-9-]+\)$')

    def test_lines_that_start_alike_keep_their_own_ids(self):
        self.store(pull(1, '## Not tested yet\n\n- [ ] **iPhone**: Open Settings and\n  tap A.\n'
                           '- [ ] **iPhone**: Open Settings and\n  tap B.\n'))
        first, second = [r[1] for r in self.rows('list') if r[0] == 'item']
        self.assertNotEqual(first, second)
        self.run_script('close', second, 'passed')
        self.assertEqual([r[4] for r in self.rows('list') if r[0] == 'item'], ['Open Settings and tap A.'])
        self.assertTrue(self.run_script('add', '1', '--place', 'iPhone', '--text', 'Open Settings and tap A.').startswith('exists'))

    def test_only_a_real_code_fence_hides_a_section(self):
        section = '\n\n## Not tested yet\n\n- [ ] **iPhone**: Step.\n'
        self.store(pull(1, '```npm test``` passes.' + section),
                   pull(2, '````markdown\n```\nx\n```' + section + '````\n'),
                   pull(3, '~~~\n```\n~~~' + section),
                   pull(4, '```sh\nnpm test\n```' + section),
                   pull(5, '```\n```sh' + section + '```\n'))
        self.assertEqual([r[1].split('#')[1][0] for r in self.rows('list') if r[0] == 'item'], ['1', '3', '4'])

    def test_a_sibling_heading_ends_the_section_and_crlf_lines_close(self):
        self.store(pull(1, '## Not tested yet\r\n\r\n- [ ] **iPhone**: Step.\r\n\r\n## Checklist\r\n\r\n- [ ] **iPhone**: Other.\r\n'))
        items = [r for r in self.rows('list') if r[0] == 'item']
        self.assertEqual([r[4] for r in items], ['Step.'])
        self.run_script('close', items[0][1], 'passed')
        self.assertRegex(self.body(1), r'Step\. \(Passed [0-9-]+\)\r\n\r\n## Checklist\r\n\r\n- \[ \] ')

    def test_list_reads_every_page_and_stops_at_the_window(self):
        body = '## Not tested yet\n\n- [ ] **iPhone**: Step.\n'
        self.store(*[pull(n, body) for n in range(1, 231)], *[pull(n, body, merged='2026-10-01') for n in range(300, 500)])
        self.assertEqual(self.rows('list')[-1], ['total', '230', '230', '2026-12-01'])
        self.assertEqual(len((self.root / 'calls.log').read_text().splitlines()), 3)

    def test_paging_follows_the_update_date_because_an_old_merge_can_be_edited_late(self):
        body = '## Not tested yet\n\n- [ ] **iPhone**: Step.\n'
        self.store(*[pull(n, body, updated='2026-12-24') for n in range(1, 100)],
                   pull(100, body, merged='2026-10-01', updated='2026-12-23'),
                   *[pull(n, body, merged='2026-12-19') for n in range(101, 111)])
        self.assertEqual(self.rows('list')[-1][1], '109')

    def test_a_failed_read_is_never_an_empty_list(self):
        (self.root / 'prs.json').write_text('not json')
        self.assertNotIn('total', self.run_script('list', code=1))

    def test_loose_finds_admissions_in_prose_and_skips_listed_prs_and_dependency_bots(self):
        self.store(pull(1, 'It works. I have not run it on a real phone. Bye.'),
                   pull(2, '**Not checked:**\n\n- A real iPhone.\n- Low battery.\n\nThe rest passed.'),
                   pull(3, "It hasn\u2019t run against a live server."),
                   pull(4, 'Not tested on a phone.\n\n## Not tested yet\n\n- [ ] **iPhone**: Try it.\n'),
                   pull(5, 'Upstream notes: not tested on Windows.', login='dependabot[bot]'),
                   pull(8, 'Upstream notes: not tested on Windows.', login='github-actions[bot]'),
                   pull(6, 'All tests passed. Notable run of luck.'),
                   pull(7, '```\nnot tested\n```\n'))
        rows = self.rows('loose')
        self.assertEqual([(r[1], r[4]) for r in rows if r[0] == 'loose'],
                         [('acme/widget#1', 'I have not run it on a real phone'),
                          ('acme/widget#2', '**Not checked:** A real iPhone. Low battery.'),
                          ('acme/widget#3', "It hasn\u2019t run against a live server.")])
        self.assertEqual(rows[-1], ['total', '3', '6', '2026-12-01'])

    def test_loose_reports_prose_under_the_heading_when_the_section_has_no_line(self):
        self.store(pull(1, '## Not tested\n\nI could not test this\non a phone.\n\nCloses #9\n'),
                   pull(2, '## Not tested yet\n\n<!-- one line per place -->\n\nThe widget on a locked iPhone.\n'),
                   pull(3, '## Not tested yet\n\nNone. Everything ran here.\n'),
                   pull(4, '## Not tested yet\n\n- [x] **iPhone**: Step. (Passed 2026-12-20)\n\nNot tried on Windows.\n'),
                   pull(5, '## Not tested yet\n\n## Notes\n\nAll good.\n'))
        self.assertEqual([(r[1], r[4]) for r in self.rows('loose') if r[0] == 'loose'],
                         [('acme/widget#1', 'I could not test this on a phone.'),
                          ('acme/widget#2', 'The widget on a locked iPhone.')])

    def test_list_and_loose_read_the_same_window(self):
        self.store()
        since = {name: self.run_script(name).split('\t')[-1] for name in ('list', 'loose')}
        self.assertEqual(since['list'], since['loose'])

    def test_close_ticks_one_line_and_leaves_every_other_byte(self):
        before = 'Intro\r\n\r\n## Not tested yet\r\n\r\n- [ ] **iPhone**: Open it. \r\n- [ ] **iPhone**: Shut it.\r\n\r\nCloses #9'
        self.store(pull(7, before))
        first, second = [r[1] for r in self.rows('list') if r[0] == 'item']
        self.assertEqual(self.run_script('close', second, 'failed', '--note', 'It\nstuck & "froze" \\1'), 'failed\t%s\n' % second)
        body = self.body(7)
        ticked = re.sub(r'Failed \d{4}-\d\d-\d\d', 'Failed DATE', body)
        self.assertEqual(ticked, before.replace('[ ] **iPhone**: Shut it.', '[x] **iPhone**: Shut it. (Failed DATE: It stuck & "froze" \\1)'))
        self.run_script('close', first.split('widget#')[1], 'passed')
        self.assertEqual(self.rows('list')[-1][1], '0')
        self.assertIn('run list again', self.run_script('close', second, 'passed', code=1))

    def test_close_refuses_a_missing_note_an_unknown_result_and_a_silent_failure(self):
        self.store(pull(7, '## Not tested yet\n\n- [ ] **iPhone**: Open it.\n'))
        item = self.rows('list')[1][1]
        self.assertIn('needs --note', self.run_script('close', item, 'dropped', code=1))
        self.assertIn('passed, failed, or dropped', self.run_script('close', item, 'fine', code=1))
        self.assertIn('not an item id', self.run_script('close', '7', 'passed', code=1))
        self.assertIn('did not keep', self.run_script('close', item, 'passed', code=1, UNTESTED_IGNORE='1'))
        self.run_script('close', item, 'passed', code=3, UNTESTED_DENY='1')
        self.assertIn('- [ ] **iPhone**: Open it.', self.body(7))

    def test_add_creates_the_section_before_the_closing_line_and_does_not_repeat(self):
        self.store(pull(8, 'Intro.\n\nCloses #42\n'), pull(9, None), pull(10, 'Intro.\n\nRobot footer'))
        added = self.run_script('add', '8', '--place', 'iPhone', '--text', 'Open it.  It\nopens.')
        self.assertEqual(self.body(8), 'Intro.\n\n## Not tested yet\n\n- [ ] **iPhone**: Open it. It opens.\n\nCloses #42')
        self.assertEqual(self.run_script('add', 'acme/widget#8', '--place', 'iPhone', '--text', 'Open it. It opens.'),
                         added.replace('added', 'exists'))
        self.run_script('add', '8', '--place', 'Watch', '--text', 'Raise it.')
        self.assertIn('It opens.\n- [ ] **Watch**: Raise it.\n\nCloses #42', self.body(8))
        self.run_script('add', '9', '--place', 'iPhone', '--text', 'Open it.')
        self.assertEqual(self.body(9), '## Not tested yet\n\n- [ ] **iPhone**: Open it.')
        self.run_script('add', '10', '--place', 'iPhone', '--text', 'Open it.')
        self.assertTrue(self.body(10).startswith('Intro.\n\nRobot footer\n\n## Not tested yet\n\n- [ ]'))
        self.assertEqual({r[1] for r in self.rows('list') if r[0] == 'item'} & {added.split('\t')[1].strip()},
                         {added.split('\t')[1].strip()})

    def test_a_retest_after_a_tick_gets_a_new_line(self):
        self.store(pull(8, '## Not tested yet\n\n- [ ] **iPhone**: Open it.\n'))
        item = self.rows('list')[1][1]
        self.run_script('close', item, 'passed')
        self.assertTrue(self.run_script('add', '8', '--place', 'iPhone', '--text', 'Open it.').startswith('added'))
        self.assertEqual(self.rows('list')[-1][1], '1')

    def test_only_rest_calls_and_the_origin_repository_from_any_remote_form(self):
        self.store(pull(1, 'x'))
        for url in ('https://github.com/acme/widget', 'ssh://git@host/acme/widget.git', 'https://proxy.test/git/acme/widget/'):
            self.git('remote', 'set-url', 'origin', url)
            self.assertEqual(self.rows('list')[-1][2], '1')
        calls = [json.loads(line) for line in (self.root / 'calls.log').read_text().splitlines()]
        self.assertEqual({call[0] for call in calls}, {'api'})
        self.git('remote', 'remove', 'origin')
        self.assertIn('--repo', self.run_script('list', code=1))


if __name__ == '__main__':
    sys.exit(unittest.main())
