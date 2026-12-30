#!/usr/bin/env python3
"""Aggregate only complete actual Godot full-match REPORT rows.

Run several seeds using tests/full_match_report.gd, then pass the log files
to this script. Save ratio = saves/(saves+goals conceded), not a tracked
shots-on-target percentage; header clearances and other saves remain distinct
from shot events in the engine.
"""
import json
import sys
from pathlib import Path


def read_report(path):
    rows = [json.loads(line.split("REPORT ", 1)[1]) for line in Path(path).read_text().splitlines() if line.startswith("REPORT ")]
    if len(rows) != 1 or not rows[0]["complete"]:
        raise ValueError(f"{path}: expected exactly one completed match")
    return rows[0]


def aggregate(rows):
    n = len(rows)
    if not n:
        raise ValueError("no matches")
    pair = lambda k: [sum(r[k][i] for r in rows) for i in (0, 1)]
    diag_pair = lambda k: [sum(r["diagnostics"][k][i] for r in rows) for i in (0, 1)]
    goals, shots, saves = pair("score"), pair("shots"), pair("keeper_saves")
    passes, completed = pair("passes"), pair("completed_passes")
    possession = [sum(r["possession_frames"][i] for r in rows) for i in (0, 1, 2)]
    active = sum(possession)
    restarts = {}
    for row in rows:
        for kind, counts in row["restart_awarded"].items():
            v = restarts.setdefault(kind, [0, 0])
            for i in (0, 1):
                v[i] += counts[i]
    loose = {k: sum(r["loose_breakdown"][k] for r in rows) for k in rows[0]["loose_breakdown"]}
    diag = {k: diag_pair(k) for k in rows[0]["diagnostics"] if isinstance(rows[0]["diagnostics"][k], list)}
    result = {
        "matches": n,
        "per_match": [{"score": r["score"], "shots": r["shots"], "saves": r["keeper_saves"], "passes": r["passes"], "completed": r["completed_passes"], "loose_pct": round(100*r["possession_frames"][2]/sum(r["possession_frames"]),2), "stoppages": r["restart_awarded"]} for r in rows],
        "totals": {"goals":goals,"shots":shots,"saves":saves,"passes":passes,"completed":completed},
        "averages": {"goals": [v/n for v in goals], "shots":[v/n for v in shots], "saves":[v/n for v in saves], "passes":[v/n for v in passes]},
        "pass_accuracy_pct": [round(100*completed[i]/max(1,passes[i]),2) for i in (0,1)],
        "save_to_save_plus_conceded_pct": [round(100*saves[i]/max(1,saves[i]+goals[1-i]),2) for i in (0,1)],
        "save_ratio_combined_pct": round(100*sum(saves)/max(1,sum(saves)+sum(goals)),2),
        "possession_pct":[round(100*v/active,2) for v in possession],
        "loose_breakdown_pct_of_loose":{k:round(100*v/max(1,possession[2]),2) for k,v in loose.items()},
        "restarts_awarded":restarts,
        "diagnostics":diag,
        "near_touchline_frames":sum(r["diagnostics"]["near_touchline_frames"] for r in rows),
        "near_goal_line_frames":sum(r["diagnostics"]["near_goal_line_frames"] for r in rows),
        "min_touchline_gaps_m":[round(r["diagnostics"]["min_touchline_gap"],2) for r in rows],
        "min_goal_line_gaps_m":[round(r["diagnostics"]["min_goal_line_gap"],2) for r in rows],
        "receiver_mean_distance_m":round(sum(r["receiver_mean_distance"]*r["receiver_frames"] for r in rows)/max(1,sum(r["receiver_frames"] for r in rows)),2),
        "receiver_gap_closing_pct":round(100*sum(r["receiver_closing_frames"] for r in rows)/max(1,sum(r["receiver_frames"] for r in rows)),2)
    }
    # Older REPORT rows have no trace. Aggregate available trace counters
    # only, never infer reasons from restarts or fabricate missing zeroes.
    traces = [r["boundary_trace"] for r in rows if isinstance(r.get("boundary_trace"), dict) and r["boundary_trace"].get("schema") == 1]
    if traces:
        def counts(key):
            totals = {}
            for trace in traces:
                for name, value in trace.get(key, {}).items():
                    totals[name] = totals.get(name, 0) + value
            return totals
        result["boundary_trace"] = {
            "matches_with_trace": len(traces),
            "exit_counts": counts("exit_counts"),
            "attempt_counts": counts("attempt_counts"),
            "retained_exit_records": sum(len(t.get("exits", [])) for t in traces),
            "retained_attempt_records": sum(len(t.get("wide_attempts", [])) for t in traces),
            "dropped_exit_records": sum(t.get("dropped_exits", 0) for t in traces),
            "dropped_attempt_records": sum(t.get("dropped_attempts", 0) for t in traces),
        }
    return result


if __name__ == "__main__":
    print(json.dumps(aggregate([read_report(p) for p in sys.argv[1:]]), indent=2, ensure_ascii=False))
