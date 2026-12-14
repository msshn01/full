import unittest
from counter import DwellCounter, parse_roi


class CounterTests(unittest.TestCase):
    def test_passersby_are_not_waiting_and_visible_people_are_not_counted_twice(self):
        counter = DwellCounter(3)
        self.assertEqual(counter.update({1, 2}, 0), 0)
        for second in (1, 2):
            counter.update({1}, second)
        self.assertEqual(counter.update({1}, 3), 1)
        self.assertEqual(counter.update({1}, 4), 1)
        self.assertEqual(counter.update(set(), 4.2), 0)

    def test_long_gap_resets_dwell_and_prunes_state(self):
        counter = DwellCounter(1)
        counter.update({1}, 0)
        self.assertEqual(counter.update({1}, 1), 1)
        self.assertEqual(counter.update({1}, 5), 0)
        counter.update(set(), 7)
        self.assertEqual(counter.tracks, {})

    def test_roi_rejects_inverted_outside_and_nan(self):
        self.assertEqual(parse_roi("0,0,1,1"), (0, 0, 1, 1))
        for value in ("1,0,0,1", "0,0,2,1", "0,0,nan,1", "wrong"):
            with self.assertRaises(Exception):
                parse_roi(value)


if __name__ == "__main__":
    unittest.main()
