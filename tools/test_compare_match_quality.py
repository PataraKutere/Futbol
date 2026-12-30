import unittest
from compare_match_quality import aggregate, compare

def row():
    return dict(complete=True, possession_frames=[40, 30, 30], loose_breakdown={
        "intended_pass": 24, "pass_no_intended": 1, "after_shot": 3, "keeper_clear": 2, "other_loose": 0},
        shots=[2, 1], score=[1, 0], passes=[7, 3], completed_passes=[5, 2], keeper_saves=[1, 1],
        diagnostics={"user_pass_attempts":[2,0],"user_pass_completed":[1,0],"ai_pass_attempts":[5,3],"ai_pass_completed":[4,2]},
        receiver_frames=24, receiver_closing_frames=20, receiver_mean_distance=9.5)

class CompareQuality(unittest.TestCase):
    def test_preserves_total_and_breakdown(self):
        m=aggregate([row()])
        self.assertEqual(m["unowned_pct"],30)
        self.assertEqual(m["unowned_breakdown_pct_active"]["intended_pass"],24)
        self.assertEqual(sum(m["unowned_breakdown_pct_active"].values()),30)
        self.assertEqual(m["controlled_player_pass_completion_pct"],50)
        self.assertEqual(m["ai_pass_completion_pct"],75)
        self.assertEqual(m["pass_completion_pct"],70)
    def test_rejects_partial_or_misaligned(self):
        r=row();r["complete"]=False
        with self.assertRaises(ValueError): aggregate([r])
        r=row();r["loose_breakdown"]["other_loose"]=1
        with self.assertRaises(ValueError): aggregate([r])
        with self.assertRaises(ValueError): compare([row()],[row()],[1,2])
    def test_unpaired_seed_and_zero_denominators(self):
        with self.assertRaises(ValueError): compare([row(),row()],[row(),row()],[1,1])
        r=row();r["passes"]=[0,0];r["completed_passes"]=[0,0]
        self.assertIsNone(aggregate([r])["pass_completion_pct"])
    def test_paired_comparison(self):
        r=row();r["possession_frames"]=[45,30,25];r["loose_breakdown"]["intended_pass"]=19
        q=compare([row()],[r],[1415])
        self.assertEqual(q["delta_percentage_points"]["unowned_pct"],-5)
        self.assertEqual(q["paired"][0]["seed"],1415)
        self.assertEqual(q["after"]["unowned_pct"],25)

if __name__=="__main__":
    unittest.main()
