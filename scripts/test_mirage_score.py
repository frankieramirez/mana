#!/usr/bin/env python3
"""Fixtures for skills/mirage/scripts/score.sh: the verdict, the change it is based on, and bad input."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parent.parent / 'skills/mirage/scripts/score.sh'
HEADER = 'board\tscore\tworst\tissue\tfix\n'


class Score(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix='mirage-'))
        self.addCleanup(shutil.rmtree, self.root)

    def boards(self, *ids):
        (self.root / 'boards.txt').write_text(''.join(i + '\n' for i in ids))

    def critic(self, number, lens, scores, header=HEADER, end='\n'):
        folder = self.root / ('round-%d' % number)
        folder.mkdir(exist_ok=True)
        rows = ['%s\t%s\t%s\tissue\tfix' % (board, *(value if isinstance(value, tuple) else (value, 'P2')))
                for board, value in scores.items()]
        (folder / (lens + '.tsv')).write_bytes((header + end.join(rows) + end).encode())

    def run_script(self, *args, cwd=None, path=None):
        return subprocess.run(['bash', str(SCRIPT), path or str(self.root), *args],
                              capture_output=True, text=True, cwd=cwd)

    def output(self, *args):
        done = self.run_script(*args)
        self.assertEqual((done.returncode, done.stderr), (0, ''))
        return done.stdout

    def verdict(self, *args):
        return self.output(*args).splitlines()[-1]

    def refused(self, *words):
        done = self.run_script()
        self.assertEqual(done.returncode, 2, done.stdout)
        self.assertNotIn('verdict', done.stdout)
        for word in words:
            self.assertIn(word, done.stderr)

    def test_the_bar_needs_the_average_every_board_and_no_blocker(self):
        self.boards('1', '2')
        self.critic(1, 'craft', {'1': 9, '2': 8})
        self.assertEqual(self.verdict(), 'verdict: stop, bar met')
        self.critic(1, 'craft', {'1': 9.9, '2': 7.9})
        self.assertEqual(self.verdict(), 'verdict: go')
        self.critic(1, 'craft', {'1': 8.4, '2': 8.5})
        self.assertEqual(self.verdict(), 'verdict: go')
        self.critic(1, 'craft', {'1': 9, '2': (9, 'P0')})
        self.assertEqual(self.verdict(), 'verdict: go')
        self.critic(1, 'craft', {'1': 8, '2': 7})
        self.assertEqual(self.verdict('--floor', '7', '--average', '7.5'), 'verdict: stop, bar met')

    def test_two_small_gains_in_a_row_stop_the_rounds(self):
        self.boards('1')
        for number, score in enumerate((6, 7, 7.05), 1):
            self.critic(number, 'craft', {'1': score})
        self.assertEqual(self.verdict(), 'verdict: go')
        self.critic(4, 'craft', {'1': 7.0})
        self.assertEqual(self.verdict(), 'verdict: stop, stalled')
        self.critic(4, 'craft', {'1': 7.5})
        self.assertEqual(self.verdict(), 'verdict: go')

    def test_a_gain_of_exactly_the_limit_is_worth_another_round(self):
        self.boards('1')
        for number, score in enumerate((7.8, 7.9, 8.0), 1):
            self.critic(number, 'craft', {'1': score})
        self.assertEqual(self.verdict(), 'verdict: go')
        self.assertEqual(self.verdict('--gain', '0.2'), 'verdict: stop, stalled')
        for scores in ((7.8, 7.85, 7.95), (7.8, 7.9, 7.95)):
            with self.subTest(scores=scores):
                for number, score in enumerate(scores, 1):
                    self.critic(number, 'craft', {'1': score})
                self.assertEqual(self.verdict(), 'verdict: go')

    def test_an_unscored_board_keeps_its_last_score(self):
        self.boards('1', '2')
        self.critic(1, 'craft', {'1': 6, '2': 9})
        self.critic(1, 'words', {'1': 9, '2': 9})
        self.critic(2, 'craft', {'1': 8})
        out = self.output()
        self.assertIn('2\t1\t8.75\t+0.50\t0\t0\n', out)
        self.assertIn('words: 9.00, not run this round\n', out)
        self.assertTrue(out.endswith('verdict: stop, bar met\n'))

    def test_a_fixed_blocker_stops_counting(self):
        self.boards('1')
        self.critic(1, 'craft', {'1': (9, 'P0')})
        self.critic(2, 'craft', {'1': (9, 'P2')})
        self.assertEqual(self.verdict(), 'verdict: stop, bar met')

    def test_a_new_board_is_no_progress(self):
        self.boards('1')
        self.critic(1, 'craft', {'1': 6})
        self.boards('1', '2')
        self.critic(2, 'craft', {'1': 6, '2': 10})
        self.assertIn('2\t2\t8.00\t+0.00\t1\t0\n', self.output())

    def test_a_cut_board_leaves_every_round(self):
        self.boards('1')
        self.critic(1, 'craft', {'1': 9, '2': 3})
        out = self.output()
        self.assertIn('1\t1\t9.00\t-\t0\t0\n', out)
        self.assertIn('not in boards.txt: 2\n', out)
        self.assertTrue(out.endswith('verdict: stop, bar met\n'))

    def test_a_skipped_board_blocks_the_bar(self):
        self.boards('1', '2')
        self.critic(1, 'craft', {'1': 9})
        out = self.output()
        self.assertIn('never scored: 2 (craft)\n', out)
        self.assertTrue(out.endswith('verdict: go\n'))

    def test_boards_a_fix_made_worse_are_named(self):
        self.boards('1', '2', '3', '4')
        self.critic(1, 'craft', {'1': 8, '2': 8, '3': 9, '4': 9})
        self.critic(2, 'craft', {'1': 8.5, '2': 7.5, '3': 9, '4': 8.6})
        out = self.output()
        self.assertIn('lowest: 2 (craft, 7.5), 1 (craft, 8.5), 4 (craft, 8.6)\n', out)
        self.assertIn('fell this round: 2 (craft, 8 to 7.5)\n', out)

    def test_picture_names_and_windows_line_ends_match_their_ids(self):
        self.boards('1', '1d')
        self.critic(1, 'craft', {'1.png': 9, '1d.png': 9}, end='\r\n')
        out = self.output()
        self.assertNotIn('never scored', out)
        self.assertTrue(out.endswith('verdict: stop, bar met\n'))
        (self.root / 'boards.txt').write_bytes(b'1\r\n1d\r\n')
        (self.root / 'round-1/craft.tsv').write_bytes(b'1\t9\r\n1d\t9\r\n')
        self.assertEqual(self.output(), out)

    def test_no_header_and_no_board_list_still_score(self):
        self.critic(1, 'craft', {'1': 9, '2': 8}, header='')
        self.assertIn('1\t2\t8.50\t-\t0\t0\n', self.output())

    def test_rounds_sort_as_numbers(self):
        for number in range(1, 12):
            self.critic(number, 'craft', {'1': number / 2})
        self.assertIn('\n11\t1\t5.50\t+0.50\t1\t0\n', self.output())

    def test_a_relative_folder_with_an_equals_sign_is_read(self):
        folder = self.root / 'a=b'
        (folder / 'round-1').mkdir(parents=True)
        (folder / 'round-1/craft.tsv').write_text('1\t9\n')
        done = self.run_script(cwd=self.root, path='a=b/')
        self.assertEqual((done.returncode, done.stdout.splitlines()[-1]), (0, 'verdict: stop, bar met'))

    def test_malformed_scores_are_refused_with_their_place(self):
        for score, why in (('8/10', 'not a number'), ('', 'not a number'), (11, 'over 10'), ('-1', 'not a number')):
            with self.subTest(score=score):
                self.critic(1, 'craft', {'1': 9, '2': score})
                self.refused('craft.tsv:3', why)
        self.critic(1, 'craft', {'1': '8/10'}, header='')
        self.refused('craft.tsv:1', 'not a number')
        self.critic(1, 'craft', {'1': 9, '1.png': 8})
        self.refused('scored twice: 1')

    def test_an_unfinished_critic_is_refused(self):
        self.critic(1, 'craft', {'1': 9})
        self.critic(1, 'words', {})
        self.refused('words.tsv', 'did not finish')
        (self.root / 'round-1/words.tsv').write_text('')
        self.refused('words.tsv', 'did not finish')
        (self.root / 'round-1/words.tsv').unlink()
        (self.root / 'round-2').mkdir()
        self.refused('round-2 has no score files')

    def test_a_gap_between_rounds_is_refused(self):
        self.critic(1, 'craft', {'1': 9})
        self.critic(3, 'craft', {'1': 9})
        self.refused('round-3 is out of order')

    def test_bad_arguments_are_refused(self):
        self.refused('no round-1')
        for args in (['--floor'], ['--floor', 'high'], ['--best'], ['second-folder']):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args).returncode, 2)
        self.assertEqual(self.run_script(path='--help').returncode, 0)


if __name__ == '__main__':
    unittest.main()
