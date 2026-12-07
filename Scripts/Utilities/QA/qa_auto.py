"""QA auto-tester runner (see QA_Auto.gd). Never writes the Issue_Log - results go to
%APPDATA%/Godot/app_userdata/Pokemon_TCG_Legacy/qa_auto/results.json for the main QA run to mark.

    py -3 Scripts/Utilities/QA/qa_auto.py run 448          one scenario (prints its checks)
    py -3 Scripts/Utilities/QA/qa_auto.py run 448,449      several
    py -3 Scripts/Utilities/QA/qa_auto.py run all          every scenario in qa_auto_scenarios.json
    py -3 Scripts/Utilities/QA/qa_auto.py summary          per-row table from the last results
    py -3 Scripts/Utilities/QA/qa_auto.py log 448 [N]      last N lines that run printed

Each run: slot 2, audio muted, window 1920x1080 placed off-screen (--position), its own process.
"""
import json
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SCEN = ROOT / "Scripts" / "Utilities" / "QA" / "qa_auto_scenarios.json"
GODOT = r"C:\Godot\Godot_v4.6.1-stable_win64_console.exe"
STATE = Path(os.environ["APPDATA"]) / "Godot" / "app_userdata" / "Pokemon_TCG_Legacy" / "qa_auto"
RESULTS = STATE / "results"
LOGS = STATE / "logs"
# TWEAKABLE: where the window goes. Off the right edge of a single 1920-wide monitor.
POSITION = os.environ.get("QA_AUTO_POS", "2600,40")
TIMEOUT = 420

sys.stdout.reconfigure(encoding="utf-8")


def scenarios() -> dict:
    return json.loads(SCEN.read_text(encoding="utf-8"))


def run_one(sid: str) -> dict:
    LOGS.mkdir(parents=True, exist_ok=True)
    RESULTS.mkdir(parents=True, exist_ok=True)
    res_file = RESULTS / f"{sid}.json"
    if res_file.exists():
        res_file.unlink()
    log_path = LOGS / f"{sid}.log"
    args = [GODOT, "--path", str(ROOT), "--position", POSITION,
            "--script", "Scripts/Utilities/QA/QA_Auto_Boot.gd", "--", f"--auto={sid}", "--window=1920x1080"]
    with open(log_path, "w", encoding="utf-8") as log:
        p = subprocess.Popen(args, cwd=str(ROOT), stdout=log, stderr=subprocess.STDOUT,
                             creationflags=0x08000000)
        try:
            p.wait(timeout=TIMEOUT)
        except subprocess.TimeoutExpired:
            subprocess.run(["taskkill", "/PID", str(p.pid), "/T", "/F"], capture_output=True)
    text = log_path.read_text(encoding="utf-8", errors="replace")
    if res_file.exists():
        res = json.loads(res_file.read_text(encoding="utf-8"))
    else:
        res = {"id": sid, "status": "error", "error": "no result file (crash?)", "checks": [], "notes": [],
               "shots": [], "covers": scenarios().get(sid, {}).get("covers", [])}
    # Log checks: strings the game must (or must not) have printed.
    for s in res.get("log_expect", []) or []:
        ok = s in text
        res["checks"].append({"ok": ok, "label": f"log has '{s}'", "detail": ""})
        if not ok and res["status"] == "pass":
            res["status"] = "fail"
    for s in res.get("log_absent", []) or []:
        ok = s not in text
        res["checks"].append({"ok": ok, "label": f"log lacks '{s}'", "detail": ""})
        if not ok and res["status"] == "pass":
            res["status"] = "fail"
    errs = [l for l in text.splitlines() if "SCRIPT ERROR" in l]
    if errs:
        res.setdefault("notes", []).append("script errors: " + " | ".join(errs[:3]))
    res_file.write_text(json.dumps(res, indent=1), encoding="utf-8")
    return res


def show(res: dict) -> None:
    print(f"== {res['id']} {res.get('title', '')}: {res['status'].upper()} {res.get('error', '')}")
    for c in res.get("checks", []):
        print(f"   {'ok ' if c['ok'] else 'BAD'} {c['label']}  [{str(c.get('detail', ''))[:160]}]")
    for n in res.get("notes", []):
        print(f"   note: {n[:300]}")
    for s in res.get("shots", []):
        print(f"   shot: {s}")


def fold() -> dict:
    """Per Issue_Log row: the worst status of every scenario covering it."""
    rank = {"pass": 0, "manual": 1, "error": 2, "fail": 3}
    rows: dict = {}
    sc = scenarios()
    for sid, s in sc.items():
        f = RESULTS / f"{sid}.json"
        if not f.exists():
            continue
        r = json.loads(f.read_text(encoding="utf-8"))
        bad = [c["label"] + " [" + str(c.get("detail", ""))[:120] + "]" for c in r.get("checks", []) if not c["ok"]]
        evidence = "; ".join(bad) if bad else "; ".join(c["label"] for c in r.get("checks", []))[:400]
        for row in s.get("covers", []):
            cur = rows.get(str(row))
            entry = {"status": r["status"], "scenario": sid, "evidence": (r.get("error") or "") + evidence,
                     "screenshots": r.get("shots", [])}
            if cur is None or rank[entry["status"]] > rank[cur["status"]]:
                rows[str(row)] = entry
    for sid, s in sc.items():
        for row in s.get("manual", []):
            rows.setdefault(str(row), {"status": "manual", "scenario": sid, "evidence": s.get("why", ""),
                                       "screenshots": []})
    (STATE / "results.json").write_text(json.dumps(rows, indent=1), encoding="utf-8")
    return rows


def main() -> None:
    if len(sys.argv) < 2:
        print(__doc__)
        return
    cmd = sys.argv[1]
    if cmd == "run":
        ids = list(scenarios().keys()) if sys.argv[2] == "all" else sys.argv[2].split(",")
        for sid in ids:
            if not scenarios()[sid].get("steps"):
                continue
            show(run_one(sid))
        fold()
    elif cmd == "summary":
        for row, e in sorted(fold().items(), key=lambda kv: int(kv[0])):
            print(f"#{row}: {e['status']:6} ({e['scenario']}) {e['evidence'][:200]}")
    elif cmd == "log":
        n = int(sys.argv[3]) if len(sys.argv) > 3 else 60
        print("\n".join((LOGS / f"{sys.argv[2]}.log").read_text(encoding="utf-8", errors="replace").splitlines()[-n:]))


if __name__ == "__main__":
    main()
