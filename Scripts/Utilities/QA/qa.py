"""Guided retest of Issue_Log 'Untested Fix' rows (see QA_Director.gd).

    py -3 Scripts/Utilities/QA/qa.py launch 385      close any QA game, start scenario #385
    py -3 Scripts/Utilities/QA/qa.py kill            close the QA game
    py -3 Scripts/Utilities/QA/qa.py next            the next scenario still to retest
    py -3 Scripts/Utilities/QA/qa.py status          how many rows are left, with / without scenarios
    py -3 Scripts/Utilities/QA/qa.py mark 385 pass ["note"]
    py -3 Scripts/Utilities/QA/qa.py mark 385 fail "what the user saw"
    py -3 Scripts/Utilities/QA/qa.py mark 510,529,535 pass   (one scenario can cover several rows)
    py -3 Scripts/Utilities/QA/qa.py log [N]         last N lines the running game printed

pass -> Status 'Issue Resolved', Fixed = today, Fix Notes gets '[date] Retested in game: PASS'.
fail -> Status 'Fix Failed', the user's words appended to Fix Failure Notes (their column).
"""
import json
import os
import subprocess
import sys
import time
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
XLSX = ROOT / "Spreadsheets" / "Issue_Log.xlsx"
SCENARIOS = ROOT / "Scripts" / "Utilities" / "QA" / "qa_scenarios.json"
GODOT = r"C:\Godot\Godot_v4.6.1-stable_win64_console.exe"
STATE_DIR = Path(os.environ["APPDATA"]) / "Godot" / "app_userdata" / "Pokemon_TCG_Legacy" / "qa"
PID_FILE = STATE_DIR / "game.pid"
LOG_FILE = STATE_DIR / "game.log"
WINDOW = "1920x1080"

COL_NUM, COL_FIX, COL_FAIL, COL_STATUS, COL_FIXED = 0, 4, 5, 6, 8


def today() -> str:
    return date.today().strftime("%d/%m/%Y")


def scenarios() -> dict:
    return json.loads(SCENARIOS.read_text(encoding="utf-8"))


def rows():
    import openpyxl
    wb = openpyxl.load_workbook(XLSX, read_only=True)
    ws = wb["Game_Issues"]
    out = {}
    for r in ws.iter_rows(min_row=2, values_only=True):
        if r and isinstance(r[COL_NUM], int):
            out[r[COL_NUM]] = r
    return out


def kill() -> None:
    if PID_FILE.exists():
        pid = PID_FILE.read_text().strip()
        if pid:
            subprocess.run(["taskkill", "/PID", pid, "/T", "/F"], capture_output=True)
        PID_FILE.unlink()


def launch(issue: str) -> None:
    sc = scenarios().get(issue)
    if sc is None:
        sys.exit(f"no scenario #{issue} in {SCENARIOS.name}")
    kill()
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    log = open(LOG_FILE, "w", encoding="utf-8")
    args = [GODOT, "--path", str(ROOT), "--script", "Scripts/Utilities/QA/QA_Director_Boot.gd",
            "--", f"--qa={issue}", f"--window={WINDOW}"]
    p = subprocess.Popen(args, cwd=str(ROOT), stdout=log, stderr=subprocess.STDOUT,
                         creationflags=0x08000000)  # CREATE_NO_WINDOW: no console, the game window still opens
    PID_FILE.write_text(str(p.pid))
    print(f"launched #{issue} (pid {p.pid}) - {sc.get('title', '')}")
    steps = sc.get("do", [])
    for i, s in enumerate([steps] if isinstance(steps, str) else steps, 1):
        print(f"  {i}. {s}")
    if sc.get("look"):
        print(f"  Look for: {sc['look']}")
    # Wait for the director to say it is ready (or the game to die) so errors surface now.
    for _ in range(90):
        time.sleep(1)
        text = LOG_FILE.read_text(encoding="utf-8", errors="replace")
        if "QA: ready" in text:
            break
        if p.poll() is not None:
            print("GAME EXITED EARLY:\n" + "\n".join(text.splitlines()[-30:]))
            return
    errs = [l for l in LOG_FILE.read_text(encoding="utf-8", errors="replace").splitlines()
            if "SCRIPT ERROR" in l or "Parse Error" in l or l.startswith("QA:")]
    for l in errs[-12:]:
        print("  log: " + l)


def mark(issue: int, result: str, note: str) -> None:
    import openpyxl
    try:
        wb = openpyxl.load_workbook(XLSX)
    except PermissionError:
        sys.exit("Issue_Log.xlsx is locked - close it in Excel")
    ws = wb["Game_Issues"]
    for row in ws.iter_rows(min_row=2):
        if row[COL_NUM].value != issue:
            continue
        stamp = today()
        if result == "pass":
            row[COL_STATUS].value = "Issue Resolved"
            row[COL_FIXED].value = stamp
            line = f"[{stamp}] Retested in game: PASS" + (f" - {note}" if note else "")
            old = row[COL_FIX].value or ""
            row[COL_FIX].value = (old + "\n" if old else "") + line
        else:
            row[COL_STATUS].value = "Fix Failed"
            line = f"[{stamp}] {note}" if note else f"[{stamp}] Retest failed"
            old = row[COL_FAIL].value or ""
            row[COL_FAIL].value = (old + "\n" if old else "") + line
        try:
            wb.save(XLSX)
        except PermissionError:
            sys.exit("Issue_Log.xlsx is locked - close it in Excel")
        print(f"#{issue} -> {row[COL_STATUS].value}")
        return
    sys.exit(f"no row #{issue}")


def status() -> None:
    sc = scenarios()
    rs = rows()
    untested = [n for n, r in rs.items() if r[COL_STATUS] == "Untested Fix"]
    covered = {int(c) for k, v in sc.items() for c in v.get("covers", [int(k)])}
    with_sc = [n for n in untested if n in covered]
    print(f"Untested Fix: {len(untested)}  with a scenario: {len(with_sc)}  without: {len(untested) - len(with_sc)}")
    for k, v in sc.items():
        left = [c for c in v.get("covers", [int(k)]) if c in untested]
        if left:
            print(f"  scenario {k}: {v.get('title', '')}  rows {left}")


def next_id() -> None:
    rs = rows()
    for k, v in scenarios().items():
        if any(c in rs and rs[c][COL_STATUS] == "Untested Fix" for c in v.get("covers", [int(k)])):
            print(k)
            return
    print("none")


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    cmd = a[0]
    if cmd == "launch":
        launch(a[1])
    elif cmd == "kill":
        kill()
    elif cmd == "mark":
        for n in a[1].split(","):
            mark(int(n), a[2].lower(), " ".join(a[3:]))
    elif cmd == "status":
        status()
    elif cmd == "next":
        next_id()
    elif cmd == "log":
        n = int(a[1]) if len(a) > 1 else 40
        print("\n".join(LOG_FILE.read_text(encoding="utf-8", errors="replace").splitlines()[-n:]))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
