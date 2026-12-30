"""Summarize 0.14.2 real-engine match reports; never invent events."""
import argparse
import json
import pathlib
import statistics

parser = argparse.ArgumentParser()
parser.add_argument("logs", nargs="+", type=pathlib.Path)
parser.add_argument("--output", required=True, type=pathlib.Path)
a = parser.parse_args()

def parse(path):
    report = None
    for line in path.read_text().splitlines():
        if line.startswith("REPORT "):
            report = json.loads(line[7:])
    if not report or not report["complete"]:
        raise SystemExit(f"Incomplete real match: {path}")
    return report

def row(report, logfile):
    diagnostics = report["diagnostics"]
    restarts = report["restart_awarded"]
    return {
        "log": logfile.name,
        "duration": report["match_duration_seconds"],
        "tactic_profiles": report.get("tactic_profiles",["BALANCED","BALANCED"]),
        "score": report["score"],
        "shots": sum(report["shots"]),
        "attempted_passes": sum(report["passes"]),
        "completed_passes": sum(report["completed_passes"]),
        "user_pass_attempts": sum(diagnostics["user_pass_attempts"]),
        "user_pass_completed": sum(diagnostics["user_pass_completed"]),
        "throws": sum(restarts.get("Taç", [0,0])),
        "corners": sum(restarts.get("Korner", [0,0])),
        "free_kicks": sum(restarts.get("Serbest vuruş", [0,0])),
        "penalties": sum(restarts.get("Penaltı", [0,0])),
        "offsides": sum(restarts.get("Ofsayt", [0,0])),
        "goal_kicks": sum(restarts.get("Aut", [0,0])),
        "referee_report": report.get("referee_report",{}),
        "yellow_cards": sum(report["referee_report"]["yellow_cards"]) if report.get("referee_report",{}).get("cards_supported") else None,
        "red_cards": sum(report["referee_report"]["red_cards"]) if report.get("referee_report",{}).get("cards_supported") else None,
        "fouls": sum(diagnostics["foul_awarded"]) if "foul_awarded" in diagnostics else None,
        "discipline": {k:v for k,v in diagnostics.items()
                       if any(fragment in k.lower() for fragment in ("yellow","red_card","dismiss","foul","card"))},
        "tactics": {k:v for k,v in diagnostics.items()
                    if any(fragment in k.lower() for fragment in ("tactical","wall","give_and_go","counter","press","support","request","ai_short_pass"))},
        "loose_pct": 100*report["possession_frames"][2]/max(1,sum(report["possession_frames"])),
    }

rows = [row(parse(p),p) for p in a.logs]
numeric = ("shots", "attempted_passes", "completed_passes", "user_pass_attempts",
           "user_pass_completed", "throws", "corners", "free_kicks",
           "penalties", "offsides", "goal_kicks", "loose_pct")
totals = {k:sum(x[k] for x in rows) for k in numeric if k!="loose_pct"}
for key in ("yellow_cards","red_cards","fouls"):
    totals[key] = sum(x[key] for x in rows) if all(x[key] is not None for x in rows) else None
summary = {
    "version":"0.14.2",
    "baseline_commit":"27b023ef0604ecd7ab20697fa24b93d4b5b8e8c2",
    "method":"Godot 4.8 headless, six real minutes per match, one scripted career athlete plus AI. No direct phone or human input test. Counts are physical match events, not scaled or injected.",
    "matches":rows,
    "totals":totals,
    "averages":{k:statistics.mean(x[k] for x in rows) for k in numeric},
    "all_pass_completion_pct":100*totals["completed_passes"]/max(1,totals["attempted_passes"]),
    "scripted_user_pass_completion_pct":100*totals["user_pass_completed"]/max(1,totals["user_pass_attempts"]),
}
a.output.write_text(json.dumps(summary,indent=2,ensure_ascii=False)+"\n")
print(json.dumps({k:v for k,v in summary.items() if k!="matches"},ensure_ascii=False,indent=2))
