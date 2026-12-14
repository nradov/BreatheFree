#!/usr/bin/env python3
"""Random-input ("monkey") testing for CI.

Builds the app with the random-input tester (tools/fuzz.jungle,
source/Fuzz.mc), runs it in the Connect IQ simulator on a virtual display
for FUZZ_SECONDS per watch, restarts it whenever it exits, and records
crashes (with the seed and the last events) and memory use. Writes
ci-results/fuzz/<watch>.md and exits non-zero if anything crashed.

Usage: tools/ci_fuzz.py <developer_key.der> <watch> [<watch> ...]
"""
import os
import queue
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from ci_screens import DISPLAY, Simulator, capture  # noqa: E402

OUT = Path("ci-results/fuzz")
SILENCE_S = 8          # no output for this long: the app has exited
CRASH_MARKERS = ("Error:", "Encountered an app crash", "Unhandled Exception", "Out Of Memory")


def run_once(prg, device, deadline):
    """One app run. Returns (events, mem samples, crash text or None, seed, ended normally)."""
    proc = subprocess.Popen(["monkeydo", str(prg), device], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, bufsize=1,
                            env=dict(os.environ, DISPLAY=DISPLAY))
    lines = queue.Queue()

    def reader():
        for line in proc.stdout:
            lines.put(line.rstrip("\n"))
        lines.put(None)

    threading.Thread(target=reader, daemon=True).start()
    log, mem, seed, crash, events = [], [], None, None, 0
    last = time.time()
    started = False
    while time.time() < deadline:
        try:
            line = lines.get(timeout=1)
        except queue.Empty:
            if time.time() - last > (SILENCE_S if started else 40):
                break
            continue
        if line is None:
            break
        last = time.time()
        log.append(line)
        parts = line.split()
        if parts[:1] == ["BFSEED"]:
            seed = parts[1]
            started = True
        elif parts[:1] == ["BFEV"]:
            events += 1
        elif parts[:1] == ["BFMEM"] and len(parts) == 4:
            mem.append((int(parts[1]), int(parts[2]), int(parts[3])))
        elif any(m in line for m in CRASH_MARKERS):
            crash = line
            # Collect the stack that follows
            end = time.time() + 3
            while time.time() < end:
                try:
                    more = lines.get(timeout=0.5)
                except queue.Empty:
                    continue
                if more is None:
                    break
                log.append(more)
            break
    proc.kill()
    return events, mem, crash, seed, log, started


def fuzz_device(device, key, sim, seconds):
    prg = Path("bin/fuzz") / device / "BreatheFree.prg"
    prg.parent.mkdir(parents=True, exist_ok=True)
    build = subprocess.run(["monkeyc", "-f", "monkey.jungle;tools/fuzz.jungle", "-d", device,
                            "-o", str(prg), "-y", key, "-w"], capture_output=True, text=True)
    report = [f"# Random-input test: {device}", ""]
    if build.returncode != 0:
        report += ["Build failed:", "```", build.stdout + build.stderr, "```"]
        return False, report, 0, 0
    deadline = time.time() + seconds
    runs = total_events = 0
    crashes = []
    peak = 0
    total_mem = 0
    run_mem = []
    while time.time() < deadline - 10:
        sim.ensure()
        events, mem, crash, seed, log, started = run_once(prg, device, deadline)
        if not started:
            sim.restart()
            continue
        runs += 1
        total_events += events
        if mem:
            peak = max(peak, max(m[1] for m in mem))
            total_mem = mem[-1][2]
            run_mem.append((mem[0][1], mem[-1][1], max(m[1] for m in mem)))
        if crash:
            crashes.append((seed, crash, log[-60:]))
            capture(OUT / f"{device}-crash-{len(crashes)}.png")
            sim.restart()
    report += [f"Runs: {runs}, events: {total_events}, crashes: {len(crashes)}",
               f"Peak memory: {peak} of {total_mem} bytes" + (f" ({100 * peak // total_mem}%)" if total_mem else ""),
               ""]
    if run_mem:
        report += ["Memory per run (first sample, last sample, peak):", "```"]
        report += [f"{a} {b} {c}" for a, b, c in run_mem]
        report += ["```", ""]
    for i, (seed, crash, log) in enumerate(crashes, 1):
        report += [f"## Crash {i} (seed {seed})", "", "```", *log, "```", ""]
    return not crashes, report, total_events, len(crashes)


def main():
    key = sys.argv[1]
    devices = sys.argv[2:]
    seconds = int(os.environ.get("FUZZ_SECONDS", "120"))
    sdk_bin = Path(shutil.which("monkeyc")).resolve().parent
    OUT.mkdir(parents=True, exist_ok=True)
    xvfb = subprocess.Popen(["Xvfb", DISPLAY, "-screen", "0", "1600x1200x24"],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(2)
    sim = Simulator(sdk_bin, OUT)
    ok_all = True
    try:
        for d in devices:
            print(f"== {d}", flush=True)
            ok, report, events, n = fuzz_device(d, key, sim, seconds)
            ok_all = ok_all and ok
            (OUT / f"{d}.md").write_text("\n".join(report) + "\n")
            print("\n".join(report[:4]), flush=True)
    finally:
        sim.stop()
        xvfb.terminate()
    sys.exit(0 if ok_all else 1)


if __name__ == "__main__":
    main()
