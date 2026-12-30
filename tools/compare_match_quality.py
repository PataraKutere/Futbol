#!/usr/bin/env python3
"""Compare complete, paired Godot match reports without reclassifying ownership.

Input is the real collected JSON report from tools/summarize_match_report.py
and recorded raw full matches (docs/balance_*.json). In-flight intended passes
remain unowned in the total. The breakdown clarifies where time is spent.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

LOOSE_KEYS = ("intended_pass", "pass_no_intended", "after_shot", "keeper_clear", "other_loose")
PAIR_KEYS = ("shots", "score", "passes", "completed_passes", "keeper_saves")


def pct(n: int, d: int) -> float | None:
    return round(100 * n / d, 2) if d else None


def validate_row(row: dict) -> None:
    if not row.get("complete"):
        raise ValueError("only complete matches are eligible")
    counts = row["possession_frames"]
    if len(counts) != 3 or any(n < 0 for n in counts) or sum(counts) <= 0:
        raise ValueError("invalid ownership counters")
    loose = row["loose_breakdown"]
    if any(loose[k] < 0 for k in LOOSE_KEYS) or sum(loose[k] for k in LOOSE_KEYS) != counts[2]:
        raise ValueError("unowned breakdown must exactly reconcile with ownership counters")
    for k in PAIR_KEYS:
        if len(row[k]) != 2 or any(n < 0 for n in row[k]):
            raise ValueError(f"invalid team counters: {k}")


def aggregate(rows: list[dict]) -> dict:
    if not rows:
        raise ValueError("no complete matches")
    for row in rows:
        validate_row(row)
    owned = [sum(row["possession_frames"][i] for row in rows) for i in range(3)]
    active = sum(owned)
    loose = {k: sum(row["loose_breakdown"][k] for row in rows) for k in LOOSE_KEYS}
    totals = {k: sum(sum(row[k]) for row in rows) for k in PAIR_KEYS}
    d = {k: sum(sum(row["diagnostics"].get(k, [0, 0])) for row in rows)
         for k in ("user_pass_attempts", "user_pass_completed", "ai_pass_attempts", "ai_pass_completed",
                   "receiver_intercepted", "receiver_timeout", "receiver_intended")}
    receiver_frames = sum(row["receiver_frames"] for row in rows)
    return {
        "matches": len(rows),
        "active_frames": active,
        "owned_pct": pct(owned[0] + owned[1], active),
        "unowned_pct": pct(owned[2], active),
        "unowned_breakdown_pct_active": {k: pct(v, active) for k, v in loose.items()},
        "unowned_breakdown_pct_of_unowned": {k: pct(v, owned[2]) for k, v in loose.items()},
        "pass_completion_pct": pct(totals["completed_passes"], totals["passes"]),
        "controlled_player_pass_completion_pct": pct(d["user_pass_completed"], d["user_pass_attempts"]),
        "ai_pass_completion_pct": pct(d["ai_pass_completed"], d["ai_pass_attempts"]),
        "pass_count": totals["passes"],
        "pass_interceptions": d["receiver_intercepted"],
        "receiver_timeout": d["receiver_timeout"],
        "receiver_intended_receptions": d["receiver_intended"],
        "receiver_gap_closing_pct": pct(sum(row["receiver_closing_frames"] for row in rows), receiver_frames),
        "receiver_mean_distance_m": round(sum(row["receiver_mean_distance"] * row["receiver_frames"] for row in rows) / receiver_frames, 2) if receiver_frames else None,
        "goals": totals["score"], "shots": totals["shots"], "keeper_saves": totals["keeper_saves"],
        "keeper_save_ratio_proxy_pct": pct(totals["keeper_saves"], totals["keeper_saves"] + totals["score"]),
    }


def compare(before: list[dict], after: list[dict], seeds: list[int]) -> dict:
    if len(before) != len(after) or len(before) != len(seeds) or len(set(seeds)) != len(seeds):
        raise ValueError("before, after and unique seeds must be paired one to one")
    a, b = aggregate(before), aggregate(after)
    metrics = ("unowned_pct", "pass_completion_pct", "controlled_player_pass_completion_pct",
               "ai_pass_completion_pct", "receiver_gap_closing_pct", "keeper_save_ratio_proxy_pct")
    return {
        "seeds": seeds, "before": a, "after": b,
        "delta_percentage_points": {m: round(b[m]-a[m], 2) if a[m] is not None and b[m] is not None else None for m in metrics},
        "paired": [{"seed": seed, "before": aggregate([u]), "after": aggregate([v])} for seed, u, v in zip(seeds, before, after)],
        "caution": "Unowned includes all in-flight passes; this is a breakdown, not an ownership reclassification. Five games are a small sample. Keeper ratio is saves/(saves+goals), not an exact shot-on-target metric. No physical device measurements."
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("report", type=Path)
    parser.add_argument("--stable-default", action="store_true", help="Compare explicit stable default reruns rather than the experimental raw_final rows")
    args = parser.parse_args()
    d = json.loads(args.report.read_text())
    after = d["stable_default_after_gate"] if args.stable_default else d["raw_final"]
    report = compare(d["raw_baseline"], after, d.get("seed_ids", d.get("seeds", [])))
    report["comparison_mode"] = "stable_default" if args.stable_default else "recorded_final"
    print(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
