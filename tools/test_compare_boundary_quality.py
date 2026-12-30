import unittest
from test_compare_match_quality import row
from compare_boundary_quality import compare, summarize

def boundary_row():
    r=row()
    r["restart_awarded"]={"Taç":[1,2],"Korner":[2,0],"Aut":[0,1]}
    r["diagnostics"].update({"touchline_cross":[1,2],"throw_awarded":[1,2],"goal_line_cross":[2,2],"corner_awarded":[2,0],"goal_kick_awarded":[0,1],"min_touchline_gap":-0.15,"near_touchline_frames":10})
    return r

class BoundaryQuality(unittest.TestCase):
    def test_counts_and_rates(self):
        r=boundary_row()
        a=summarize([r,r])
        self.assertEqual(a["events"]["Taç"],6)
        self.assertEqual(a["events_per_match"]["Korner"],2)
        self.assertEqual(a["matches_with_event"]["Taç"],2)
        self.assertTrue(a["physical_throw_counters_match"])
        self.assertTrue(a["physical_goal_line_counters_match"])
    def test_paired_difference(self):
        a=boundary_row();b=boundary_row(); b["restart_awarded"]["Taç"]=[0,2]
        d=compare([a],[b],[1415])
        self.assertEqual(d["event_difference"]["Taç"],-1)
        self.assertEqual(d["paired"][0]["seed"],1415)
    def test_counter_mismatch_visible(self):
        a=boundary_row();a["diagnostics"]["touchline_cross"]=[0,0]
        self.assertFalse(summarize([a])["physical_throw_counters_match"])
    def test_same_seed_validation(self):
        with self.assertRaises(ValueError): compare([boundary_row()],[boundary_row()],[1,2])

if __name__=="__main__": unittest.main()
