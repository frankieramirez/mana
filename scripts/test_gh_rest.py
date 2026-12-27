#!/usr/bin/env python3
"""Runs the GitHub scripts against a fake gh that refuses everything except REST.

The fake keeps its repository in a JSON file, so a write is checked by reading it back.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent
SKILLS = ROOT / 'skills'

FAKE_GH = r'''#!/usr/bin/env python3
import json, os, re, subprocess, sys, urllib.parse
path = os.environ['FAKE_GH_STATE']
state = json.load(open(path))
args = sys.argv[1:]

def stop(message, code=1):
    print(message, file=sys.stderr)
    sys.exit(code)

def answer(value):
    if jq is None:
        print(json.dumps(value))
    else:
        done = subprocess.run(['jq', '-rc', jq], input=json.dumps(value), text=True, capture_output=True)
        sys.stdout.write(done.stdout)
        if done.returncode:
            stop(done.stderr)
    sys.exit(0)

with open(path + '.log', 'a') as log:
    log.write(json.dumps(args) + '\n')
if args[0] != 'api' or '--paginate' in args:
    stop(state['porcelain'])
jq, method, fields, endpoint, rest = None, None, {}, None, args[1:]
while rest:
    word = rest.pop(0)
    if word == '--jq':
        jq = rest.pop(0)
    elif word in ('-X', '--method'):
        method = rest.pop(0)
    elif word in ('-f', '-F'):
        key, value = rest.pop(0).split('=', 1)
        if word == '-F' and value.startswith('@'):
            value = open(value[1:]).read()
        if key.endswith('[]'):
            fields.setdefault(key[:-2], []).append(value)
        else:
            fields[key] = value
    else:
        endpoint = word
if endpoint == 'graphql':
    stop(state['graphql'])
if endpoint == 'user':
    if not state.get('login'):
        stop('gh: Resource not accessible by integration (HTTP 403)')
    answer({'login': state['login']})
method = method or ('POST' if fields else 'GET')
url = urllib.parse.urlsplit(endpoint)
if method == 'GET':
    fields = dict(urllib.parse.parse_qsl(url.query), **fields)
parts = url.path.split('/')
if parts[:3] != ['repos', 'acme', 'widgets']:
    stop('gh: Not Found (HTTP 404)')
parts = [urllib.parse.unquote(p) for p in parts[3:]]
issues, pulls = state['issues'], state['pulls']

def page(rows):
    size, number = int(fields.get('per_page', 30)), int(fields.get('page', 1))
    answer(rows[(number - 1) * size:number * size])

def save(value):
    json.dump(state, open(path, 'w'))
    answer(value)

def issue(number):
    return next((i for i in issues if i['number'] == int(number)), None) or stop('gh: Not Found (HTTP 404)')

if not parts:
    answer({'full_name': 'acme/widgets', 'name': 'widgets', 'default_branch': 'main',
            'html_url': 'https://github.com/acme/widgets', 'owner': {'login': 'acme'}})
if parts == ['labels']:
    if method == 'GET':
        page([{'name': n} for n in state['labels']])
    state['labels'].append(fields['name'])
    save({'name': fields['name']})
if parts == ['issues']:
    if method == 'POST':
        number = max(i['number'] for i in issues) + 1
        issues.append({'number': number, 'id': number * 1000, 'title': fields['title'], 'body': fields['body'],
                       'state': 'open', 'labels': [{'name': n} for n in fields.get('labels', [])], 'assignees': [],
                       'html_url': 'https://github.com/acme/widgets/issues/%d' % number,
                       'created_at': '2026-02-01T00:00:00Z', 'updated_at': '2026-02-01T00:00:00Z'})
        save(issues[-1])
    wanted = fields.get('state', 'open')
    named = [n for n in fields.get('labels', '').split(',') if n]
    page([i for i in issues if wanted in ('all', i['state'])
          and all(n in [l['name'] for l in i['labels']] for n in named)])
if parts[0] == 'issues' and len(parts) == 2:
    found = issue(parts[1])
    if method == 'PATCH':
        found.update(fields)
        save(found)
    answer(found)
if parts[0] == 'issues':
    found, kind = issue(parts[1]), parts[2]
    if kind == 'comments':
        if method == 'GET':
            page(found.get('comments_list', []))
        found.setdefault('comments_list', []).append(
            {'user': {'login': 'helper[bot]'}, 'created_at': '2026-02-02T00:00:00Z', 'body': fields['body'],
             'html_url': found['html_url'] + '#1'})
        save(found['comments_list'][-1])
    if kind == 'labels' and method == 'POST':
        found['labels'] += [{'name': n} for n in fields['labels']]
        save(found['labels'])
    if kind == 'labels':
        if parts[3] not in [l['name'] for l in found['labels']]:
            stop('gh: Label does not exist (HTTP 404)')
        found['labels'] = [l for l in found['labels'] if l['name'] != parts[3]]
        save(found['labels'])
    if kind == 'assignees':
        names = [n for n in fields['assignees'] if n in state['assignable']]
        if method == 'POST':
            found['assignees'] += [{'login': n} for n in names]
        else:
            found['assignees'] = [a for a in found['assignees'] if a['login'] not in names]
        save(found)
    if kind == 'sub_issues':
        if method == 'GET':
            page([i for i in issues if i.get('parent') == found['number']])
        next(i for i in issues if i['id'] == int(fields['sub_issue_id']))['parent'] = found['number']
        save(found)
    if kind == 'parent':
        if not found.get('parent'):
            print('{"message":"Not Found"}')
            stop('gh: Not Found (HTTP 404)')
        answer(issue(found['parent']))
    if parts[2:] == ['dependencies', 'blocked_by']:
        if method == 'GET':
            page([issue(n) for n in found.get('blockers', [])])
        found.setdefault('blockers', []).append(int(fields['issue_id']) // 1000)
        save(found)
if parts == ['pulls']:
    page([p for p in pulls if fields['head'] == 'acme:' + p['head']['ref']])
if parts[0] == 'pulls':
    found = next((p for p in pulls if p['number'] == int(parts[1])), None) or stop('gh: Not Found (HTTP 404)')
    if len(parts) == 2:
        answer(found)
    page(found[parts[2] + '_list'])
if parts[0] == 'commits':
    if parts[1] not in state['commits']:
        stop('gh: No commit found for SHA (HTTP 422)')
    if len(parts) == 2:
        answer({'sha': parts[1]})
    size, number = int(fields['per_page']), int(fields['page'])
    if parts[2] == 'check-runs':
        answer({'check_runs': state['check_runs'][(number - 1) * size:number * size]})
    answer({'statuses': state['statuses'][(number - 1) * size:number * size]})
stop('gh: Not Found (HTTP 404) ' + endpoint)
'''


def issue(number, body='', labels=(), assignees=(), state='open', **extra):
    return dict({'number': number, 'id': number * 1000, 'title': 'Issue %d' % number, 'body': body, 'state': state,
                 'labels': [{'name': n} for n in labels], 'assignees': [{'login': a} for a in assignees],
                 'html_url': 'https://github.com/acme/widgets/issues/%d' % number,
                 'created_at': '2026-01-01T%02d:%02d:00Z' % (number // 60, number % 60),
                 'updated_at': '2026-01-01T00:00:00Z'}, **extra)


def comment(number, body, author='reviewer', reply_to=None, line=3):
    found = {'id': number, 'node_id': 'PRRC_%d' % number, 'user': {'login': author}, 'body': body,
             'html_url': 'https://github.com/acme/widgets/pull/7#discussion_r%d' % number, 'path': 'src/a.py',
             'line': line, 'original_line': 3, 'start_line': None, 'original_start_line': None,
             'subject_type': 'line', 'created_at': '2026-01-01T00:00:00Z', 'updated_at': '2026-01-01T00:00:00Z'}
    if reply_to:
        found['in_reply_to_id'] = reply_to
    return found


def pull(**extra):
    repo = {'name': 'widgets', 'full_name': 'acme/widgets'}
    return dict({'number': 7, 'title': 'Add a thing', 'body': 'Body', 'draft': False, 'state': 'open', 'merged_at': None,
                 'html_url': 'https://github.com/acme/widgets/pull/7', 'mergeable': True, 'mergeable_state': 'clean',
                 'user': {'login': 'author'}, 'head': {'sha': 'a' * 40, 'ref': 'feature', 'repo': repo,
                                                      'user': {'login': 'acme'}},
                 'base': {'ref': 'main', 'repo': repo}, 'comments_list': [], 'reviews_list': []}, **extra)


@unittest.skipUnless(shutil.which('jq'), 'the fake gh runs --jq filters through jq')
class RestOnly(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.tmp = Path(scratch.name).resolve()
        for name in ('bin', 'scratch', 'work'):
            (self.tmp / name).mkdir()
        (self.tmp / 'bin/gh').write_text(FAKE_GH)
        (self.tmp / 'bin/gh').chmod(0o755)
        self.work = self.tmp / 'work'
        self.env = {k: v for k, v in os.environ.items()
                    if not k.startswith(('BASH_FUNC_', 'GIT_', 'GH_')) and k != 'BASH_ENV'}
        self.env.update(PATH='%s:%s' % (self.tmp / 'bin', self.env['PATH']), TMPDIR=str(self.tmp / 'scratch'),
                        FAKE_GH_STATE=str(self.tmp / 'state.json'), WARD_STATE_ROOT=str(self.tmp / 'ward'),
                        GIT_CONFIG_GLOBAL=str(self.tmp / 'gitconfig'), GIT_CONFIG_NOSYSTEM='1',
                        GIT_AUTHOR_NAME='Test', GIT_AUTHOR_EMAIL='test@example.invalid',
                        GIT_COMMITTER_NAME='Test', GIT_COMMITTER_EMAIL='test@example.invalid')
        self.git('init', '-q', '-b', 'feature')
        self.git('remote', 'add', 'origin', 'http://proxy.invalid/git/acme/widgets.git')
        self.state(issues=[issue(1)])

    def git(self, *args, cwd=None):
        return subprocess.run(['git', *args], cwd=cwd or self.work, env=self.env, check=True, capture_output=True,
                              text=True).stdout.strip()

    def state(self, **values):
        base = dict(porcelain='only gh api is allowed here', graphql='only REST paths are allowed here', labels=[],
                    issues=[], pulls=[pull()], commits=['a' * 40], check_runs=[], statuses=[], assignable=[])
        base.update(values)
        (self.tmp / 'state.json').write_text(json.dumps(base))

    def saved(self, number):
        rows = json.loads((self.tmp / 'state.json').read_text())['issues']
        return next(i for i in rows if i['number'] == number)

    def run_script(self, script, *args, code=0, stdin=''):
        done = subprocess.run(['bash', str(SKILLS / script), *map(str, args)], cwd=self.work, env=self.env,
                              input=stdin, capture_output=True, text=True)
        self.assertEqual(done.returncode, code, (args, done.stdout, done.stderr))
        self.assertEqual(sorted(p.name for p in (self.tmp / 'scratch').glob('gh-rest.*')), [])
        return done

    def tickets(self, *args, **kw):
        return self.run_script('sift/scripts/tickets.sh', *args, **kw)

    def any(self, *args, code=0):
        done = subprocess.run(['bash', '-c', 'set -euo pipefail; . "$1"; trap gh_rest_done EXIT; shift; gh_any "$@"',
                               '_', str(SKILLS / 'sift/scripts/gh-rest.sh'), *args], cwd=self.work, env=self.env,
                              capture_output=True, text=True)
        self.assertEqual(done.returncode, code, (args, done.stdout, done.stderr))
        return done

    # --- the library

    def test_output_has_the_shape_gh_prints(self):
        self.state(issues=[issue(1, labels=['bug'])], check_runs=[
            {'name': 'unit', 'status': 'completed', 'conclusion': 'success', 'html_url': 'u'},
            {'name': 'lint', 'status': 'completed', 'conclusion': 'failure', 'html_url': 'l'},
            {'name': 'slow', 'status': 'in_progress', 'conclusion': None, 'html_url': 's'}],
            statuses=[{'context': 'deploy', 'state': 'pending', 'target_url': None}])
        self.assertEqual(json.loads(self.any('repo', 'view', '--json', 'nameWithOwner,url').stdout),
                         {'nameWithOwner': 'acme/widgets', 'url': 'https://github.com/acme/widgets'})
        self.assertEqual(self.any('issue', 'view', '1', '--json', 'state,labels', '--jq',
                                  '"\\(.state) \\(.labels[0].name)"').stdout, 'OPEN bug\n')
        for target in ('7', 'https://github.com/acme/widgets/pull/7', None):
            view = self.any('pr', 'view', *filter(None, [target]), '--json', 'number,state,headRefName,mergeable')
            self.assertEqual(json.loads(view.stdout), {'number': 7, 'state': 'OPEN', 'headRefName': 'feature',
                                                       'mergeable': 'MERGEABLE'})
        checks = json.loads(self.any('pr', 'checks', '7', '--json', 'name,state,bucket,link').stdout)
        self.assertEqual([(c['name'], c['state'], c['bucket']) for c in checks],
                         [('unit', 'SUCCESS', 'pass'), ('lint', 'FAILURE', 'fail'), ('slow', 'IN_PROGRESS', 'pending'),
                          ('deploy', 'PENDING', 'pending')])

    def test_every_page_is_read(self):
        # A page of nothing but pull requests prints no rows and must not end the listing.
        rows = [issue(n, pull_request={}) for n in range(1, 101)] + [issue(n) for n in range(101, 231)]
        self.state(issues=rows)
        listed = self.any('issue', 'list', '--state', 'open', '--json', 'number', '--jq', '.[].number').stdout.split()
        self.assertEqual(listed, [str(n) for n in range(101, 231)])
        paged = self.any('api', '--paginate', 'repos/acme/widgets/issues?state=all', '--jq', '.[].number').stdout.split()
        self.assertEqual(len(paged), 230)

    def test_unknown_requests_fail(self):
        self.assertIn('no REST form for the field closedAt',
                      self.any('pr', 'view', '7', '--json', 'closedAt', code=1).stderr)
        self.assertIn('no REST form for: gh pr merge 7', self.any('pr', 'merge', '7', code=1).stderr)

    def test_a_passing_failure_is_not_a_refusal(self):
        for reason in ('gh: API rate limit exceeded for user (HTTP 403)', 'gh: Bad Gateway (HTTP 502)',
                       'gh: Too Many Requests (HTTP 429)'):
            self.state(graphql=reason, porcelain=reason, issues=[issue(1)])
            self.assertIn(reason, self.any('issue', 'view', '1', '--json', 'state', code=1).stderr)
            self.run_script('remedy/scripts/pr-threads', 'fetch', 7, 'acme/widgets', code=1)

    # --- tickets

    def test_ticket_reads(self):
        self.state(issues=[issue(1, body='Work kind: build', labels=['ready']),
                           issue(2, labels=['ready'], blockers=[5], parent=1), issue(3, labels=['ready'], assignees=['sam']),
                           issue(4, body='the needle', labels=['ready'], parent=1,
                                 comments_list=[{'user': {'login': 'sam'}, 'created_at': 'then', 'body': 'a note'}]),
                           issue(5)])
        self.assertEqual(self.tickets('check').stdout, 'tracker\tgithub\nuser\tnone\nproject\tacme/widgets\n')
        self.assertEqual([r.split('\t')[0] for r in self.tickets('list', 'ready').stdout.splitlines()],
                         ['1', '2', '3', '4'])
        self.assertEqual([r.split('\t')[0] for r in self.tickets('list', '--unlabeled').stdout.splitlines()], ['5'])
        self.assertIn('--- sam then\na note', self.tickets('view', 4).stdout)
        self.assertEqual(self.tickets('find', 'needle').stdout.split('\t')[0], '4')
        self.assertEqual(self.tickets('blocked', 2).stdout, '5\n')
        self.assertEqual(self.tickets('next', 'ready').stdout.split('\t')[0], '4')

    def test_ticket_writes(self):
        self.state(issues=[issue(1, labels=['needs info: v1/2']), issue(2, state='closed', assignees=['sam'])],
                   assignable=['sam'])
        self.tickets('ensure-labels', 'ready')
        number = self.tickets('create', 'New one', '--label', 'ready', stdin='line one\n\nline "two"\n').stdout.split('\t')[0]
        self.assertEqual(self.saved(int(number))['body'].rstrip('\n'), 'line one\n\nline "two"')
        self.tickets('label', 1, '--add', 'ready', '--remove', 'needs info: v1/2')
        self.assertEqual(self.saved(1)['labels'], [{'name': 'ready'}])
        self.tickets('label', 1, '--remove', 'never there')
        self.tickets('comment', 1, stdin='hello')
        self.assertEqual(self.saved(1)['comments_list'][0]['body'], 'hello')
        self.tickets('wire', 1, number)
        self.assertEqual(self.tickets('blocked', 1).stdout.strip(), number)
        self.tickets('update-body', 1, stdin='replaced')
        self.assertEqual(self.tickets('body', 1).stdout.strip(), 'replaced')
        self.tickets('close', 1)
        self.assertEqual(self.saved(1)['state'], 'closed')
        self.tickets('reopen', 2)
        self.assertEqual((self.saved(2)['state'], self.saved(2)['assignees']), ('open', []))

    def test_nobody_to_assign(self):
        self.state(issues=[issue(1, labels=['ready']), issue(2, assignees=['sam'])])
        for script, args in (('sift/scripts/tickets.sh', ('next', 'ready', '--claim')),
                             ('sift/scripts/tickets.sh', ('claim', 1)), ('scry/scripts/map.sh', ('claim', 1))):
            self.assertIn('no GitHub user', self.run_script(script, *args, code=3).stderr)
        self.assertEqual(self.saved(1)['assignees'], [])
        self.assertIn('already claimed by sam', self.tickets('claim', 2, code=1).stderr)

    def test_a_user_token_still_claims(self):
        self.state(issues=[issue(1, labels=['ready'])], login='sam', assignable=['sam'])
        self.assertEqual(self.tickets('next', 'ready', '--claim').stdout.split('\t')[0], '1')
        self.assertEqual(self.saved(1)['assignees'], [{'login': 'sam'}])
        self.state(issues=[issue(1, labels=['ready'])], login='sam')
        self.assertIn('would not assign sam', self.tickets('claim', 1, code=3).stderr)

    # --- maps

    def test_map(self):
        self.state(issues=[issue(1, labels=['scry:map']), issue(2, labels=['scry:task'], parent=1, blockers=[3]),
                           issue(3, labels=['scry:research'], parent=1)])
        self.assertEqual(self.run_script('scry/scripts/map.sh', 'frontier', 1).stdout.split('\t')[0], '3')
        self.assertEqual(len(self.run_script('scry/scripts/map.sh', 'children', 1).stdout.splitlines()), 2)
        self.assertEqual(self.run_script('scry/scripts/map.sh', 'parent', 2).stdout.strip(), '1')
        self.assertEqual(self.run_script('scry/scripts/map.sh', 'parent', 1).stdout.strip(), '')

    # --- review threads

    def reviewed(self, **extra):
        return pull(comments_list=[comment(11, 'fix "this"\tnow'), comment(12, 'second', line=None),
                                   comment(13, 'done', author='author', reply_to=11)],
                    reviews_list=[{'user': {'login': 'reviewer'}, 'state': 'COMMENTED', 'body': 'overall',
                                   'submitted_at': 'then', 'node_id': 'R1'}], **extra)

    def test_threads(self):
        self.state(pulls=[self.reviewed()], issues=[issue(7, comments_list=[
            {'user': {'login': 'author'}, 'created_at': 't', 'body': 'mine', 'html_url': 'h'},
            {'user': {'login': 'bot'}, 'created_at': 't', 'body': 'theirs', 'html_url': 'h'}])])
        found = json.loads(self.run_script('remedy/scripts/pr-threads', 'fetch', 7).stdout)
        self.assertEqual((found['resolution'], found['pending_review']), ('unknown', None))
        self.assertEqual([[c['body'] for c in t['comments']] for t in found['review_threads']],
                         [['fix "this"\tnow', 'done'], ['second']])
        self.assertEqual([(t['id'], t['isOutdated']) for t in found['review_threads']], [(None, False), (None, True)])
        self.assertEqual([c['body'] for c in found['pr_comments']], ['theirs'])
        self.assertEqual([c['body'] for c in found['review_bodies']], ['overall'])
        thread = json.loads(self.run_script('remedy/scripts/pr-threads', 'thread', 7, 'PRRC_13').stdout)
        self.assertEqual((thread['path'], thread['isResolved']), ('src/a.py', None))
        self.run_script('remedy/scripts/pr-threads', 'thread', 7, 'PRRC_1', code=1)
        self.assertIn('cannot resolve', self.run_script('remedy/scripts/pr-threads', 'resolve', 'PRRT_1', code=3).stderr)

    def test_watch(self):
        checks = [{'name': 'unit', 'status': 'completed', 'conclusion': 'success', 'html_url': 'u'}]
        self.state(pulls=[self.reviewed()], issues=[issue(7)], check_runs=checks)
        snap = lambda: json.loads(self.run_script('ward/scripts/pr-watch.sh', 'snapshot', 'auto').stdout)
        first = snap()
        self.assertEqual([c['bucket'] for c in first['checks']], ['pass'])
        inline = {i['key']: i for i in first['feedback'] if i['data']['kind'] == 'inline'}
        self.assertEqual(sorted(inline), ['thread:rest-11', 'thread:rest-12'])
        item = inline['thread:rest-11']
        self.assertEqual((item['data']['resolved'], item['data']['threadId'], item['acknowledged']), (None, None, False))
        self.run_script('ward/scripts/pr-watch.sh', 'ack', first['pr']['url'], '%s@%s' % (item['key'], item['version']))
        acknowledged = lambda: {i['key']: i['acknowledged'] for i in snap()['feedback']}['thread:rest-11']
        self.assertTrue(acknowledged())
        changed = self.reviewed()
        changed['comments_list'].append(comment(14, 'not quite', reply_to=11))
        self.state(pulls=[changed], issues=[issue(7)], check_runs=checks)
        self.assertFalse(acknowledged())

    # --- merge preparation

    def test_prepare(self):
        origin = self.tmp / 'acme/widgets.git'
        origin.mkdir(parents=True)
        self.git('init', '-q', '--bare', cwd=origin)
        self.git('remote', 'set-url', 'origin', str(origin))
        self.git('commit', '-q', '--allow-empty', '-m', 'one')
        self.git('push', '-q', 'origin', 'feature', 'feature:main')
        prepare = lambda code=0: self.run_script('mend/scripts/prepare-pr.sh', 7, code=code)
        self.assertIn('GitHub does not hold the head', prepare(1).stderr)
        self.state(commits=[self.git('rev-parse', 'HEAD')])
        self.assertIn('head=feature', prepare().stdout)
        self.git('remote', 'set-url', '--push', 'origin', str(self.tmp / 'elsewhere/acme/widgets.git'))
        self.assertIn('cannot verify an origin push destination', prepare(1).stderr)


if __name__ == '__main__':
    sys.exit(unittest.main())
