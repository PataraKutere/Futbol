#!/usr/bin/env python3
"""Compare actual match boundary event rates, retaining paired seeds and raw counts."""
from __future__ import annotations
import argparse
import json
from pathlib import Path
from compare_match_quality import aggregate, pct

RESTART_KEYS = ("Taç", "Korner", "Aut", "Ofsayt", "Serbest vuruş", "Penaltı", "Santra")
DIAG_KEYS = ("touchline_cross", "goal_line_cross", "throw_awarded", "corner_awarded", "goal_kick_awarded", "offside_calls", "offside_flagged_kicks")


def summarize(rows: list[dict]) -> dict:
    quality = aggregate(rows)
    n = len(rows)
    events = {k: sum(sum(row["restart_awarded"].get(k, [0, 0])) for row in rows) for k in RESTART_KEYS}
    diag = {k: sum(sum(row["diagnostics"].get(k, [0, 0])) for row in rows) for k in DIAG_KEYS}
    events_by_team = {k: [sum(row["restart_awarded"].get(k, [0, 0])[i] for row in rows) for i in (0,1)] for k in RESTART_KEYS}
    def covered(k): return sum(1 for row in rows if sum(row["restart_awarded"].get(k, [0, 0])) > 0)
    min_gap = [float(row["diagnostics"]["min_touchline_gap"]) for row in rows]
    near = sum(row["diagnostics"]["near_touchline_frames"] for row in rows)
    return {"matches": n, "quality": quality, "events": events, "events_by_team": events_by_team,
            "events_per_match": {k: round(v/n, 2) for k,v in events.items()},
            "matches_with_event": {k: covered(k) for k in RESTART_KEYS}, "physical_counters": diag,
            "near_touchline_frames": near, "near_touchline_active_pct": pct(near,quality["active_frames"]),
            "min_touchline_gap_m": [round(v,2) for v in min_gap],
            "physical_throw_counters_match": diag["touchline_cross"] == diag["throw_awarded"],
            "physical_goal_line_counters_match": diag["goal_line_cross"] == diag["corner_awarded"]+diag["goal_kick_awarded"]+quality["goals"]}


def compare(before: list[dict],after: list[dict],seed_ids: list[int]) -> dict:
    if len(before)!=len(after) or len(before)!=len(seed_ids) or len(set(seed_ids))!=len(seed_ids):
        raise ValueError("complete before/after rows must use unique matched seeds")
    a,b=summarize(before),summarize(after)
    return {"seed_ids":seed_ids,"baseline":a,"final":b,
            "event_difference":{k:b["events"][k]-a["events"][k] for k in RESTART_KEYS},
            "paired":[{"seed":s,"baseline":summarize([x]),"final":summarize([y])} for s,x,y in zip(seed_ids,before,after)],
            "caution":"Natural counts come only from full matches. Controlled boundary scenarios and deliberately set restarts are not included. Rates are 90-minute simulated match averages, not a universal football expectation. Keep both physical and restart counters visible."}


if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("report",type=Path);args=p.parse_args()
    d=json.loads(args.report.read_text())
    print(json.dumps(compare(d["raw_baseline"],d["raw_final"],d.get("seed_ids",d.get("seeds",[]))),indent=2,ensure_ascii=False))
