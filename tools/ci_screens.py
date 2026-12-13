#!/usr/bin/env python3
"""Screenshot tour for CI.

For each watch in tools/screen_devices.txt: builds the app with the tour
(tools/tour.jungle), runs it in the Connect IQ simulator on a virtual X
display, and captures the display each time the app prints
"BFSHOT <name> <width> <height>". Writes ci-results/screens/<watch>/<name>.png
(cropped to the watch display, at native resolution), a contact sheet per
watch, the simulator/app output, and ci-results/screens/SUMMARY.md.

Usage: tools/ci_screens.py <developer_key.der>   (needs Xvfb, ImageMagick,
the SDK's bin folder on PATH and the device files downloaded)
"""
import os
import queue
import shutil
import subprocess
import sys
import threading
import time
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

OUT = Path("ci-results/screens")
DISPLAY = ":99"
TOUR_TIMEOUT_S = 150


def log(msg):
    print(msg, flush=True)


def capture(path):
    subprocess.run(["import", "-display", DISPLAY, "-window", "root", str(path)],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def start_simulator(sdk_bin, log_path):
    """Starts the simulator and waits (up to 60 s) for its window."""
    env = dict(os.environ, DISPLAY=DISPLAY)
    sim = subprocess.Popen([str(sdk_bin / "simulator")], env=env,
                           stdout=open(log_path, "w"), stderr=subprocess.STDOUT)
    probe = Path("/tmp/bf-probe.png")
    for _ in range(60):
        time.sleep(1)
        if sim.poll() is not None:
            break
        capture(probe)
        if Image.open(probe).getbbox() is not None:
            time.sleep(3)  # let it finish starting up
            break
    return sim


def stop_simulator(sim):
    sim.terminate()
    try:
        sim.wait(10)
    except subprocess.TimeoutExpired:
        sim.kill()
    subprocess.run(["pkill", "-f", "bin/simulator"], check=False)
    time.sleep(1)


def display_mask(white, black):
    """The pixels that differ between the two calibration frames: the watch
    display inside the simulator window (round, square or semi-octagonal)."""
    diff = ImageChops.difference(Image.open(white).convert("RGB"), Image.open(black).convert("RGB"))
    return diff.convert("L").point(lambda v: 255 if v > 60 else 0)


def screen_image(path, mask, box, w, h):
    """The display only: cropped, outside the display painted black, at the
    watch's native resolution."""
    img = Image.open(path).convert("RGB")
    img = Image.composite(img, Image.new("RGB", img.size, "black"), mask).crop(box)
    if img.size != (w, h):
        img = img.resize((w, h), Image.NEAREST)
    return img


def run_device(device, key, sdk_bin):
    dev_out = OUT / device
    raw = dev_out / "raw"
    shutil.rmtree(dev_out, ignore_errors=True)
    raw.mkdir(parents=True)
    prg = Path("bin/tour") / device / "BreatheFree.prg"
    prg.parent.mkdir(parents=True, exist_ok=True)

    build = subprocess.run(["monkeyc", "-f", "monkey.jungle;tools/tour.jungle", "-d", device,
                            "-o", str(prg), "-y", key, "-w"], capture_output=True, text=True)
    (dev_out / "build.txt").write_text(build.stdout + build.stderr)
    if build.returncode != 0:
        return "build failed", []

    sim = start_simulator(sdk_bin, dev_out / "simulator.txt")
    shots = []  # (name, w, h, raw path)
    output = []
    status = "timeout"
    try:
        capture(dev_out / "simulator-started.png")
        proc = subprocess.Popen(["monkeydo", str(prg), device], stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, bufsize=1,
                                env=dict(os.environ, DISPLAY=DISPLAY))
        lines = queue.Queue()

        def reader():
            for line in proc.stdout:
                lines.put(line.rstrip("\n"))
            lines.put(None)

        threading.Thread(target=reader, daemon=True).start()
        deadline = time.time() + TOUR_TIMEOUT_S
        while time.time() < deadline:
            try:
                line = lines.get(timeout=1)
            except queue.Empty:
                continue
            if line is None:
                if status == "timeout":
                    status = "app exited early"
                break
            output.append(line)
            parts = line.strip().split()
            if len(parts) == 4 and parts[0] == "BFSHOT":
                path = raw / (parts[1] + ".png")
                capture(path)
                shots.append((parts[1], int(parts[2]), int(parts[3]), path))
            elif line.strip() == "BFTOUR DONE":
                status = "ok"
                break
            elif "Error" in line or "ERROR" in line:
                status = "app error"
        proc.kill()
    finally:
        if status != "ok":
            capture(dev_out / "last-screen.png")
        stop_simulator(sim)
    (dev_out / "output.txt").write_text("\n".join(output) + "\n")

    names = [s[0] for s in shots]
    if "calib-white" not in names or "calib-black" not in names:
        return status + " (no calibration frames)", []
    white = [s for s in shots if s[0] == "calib-white"][0]
    black = [s for s in shots if s[0] == "calib-black"][0]
    mask = display_mask(white[3], black[3])
    box = mask.getbbox()
    if box is None:
        return status + " (display not found)", []
    w, h = white[1], white[2]
    metrics = {}
    for line in output:
        parts = line.split()
        if len(parts) == 5 and parts[0] == "BFFONT":
            metrics[parts[1]] = parts[2:]
    font_rows = []
    saved = []
    for name, _, _, path in shots:
        if name.startswith("calib"):
            continue
        if name.startswith("font-"):
            img = screen_image(path, mask, box, w, h).convert("L")
            ink = img.point(lambda v: 255 if v > 128 else 0).getbbox()
            m = metrics.get(name, ["?", "?", "?"])
            if ink:
                digit = ink[3] - ink[1]
                center = (ink[1] + ink[3]) / 2 - h / 2
                font_rows.append([name, *m, str(digit), f"{center:+.1f}", str(ink[2] - ink[0])])
            else:
                font_rows.append([name, *m, "-", "-", "-"])
            continue
        img = screen_image(path, mask, box, w, h)
        target = dev_out / (name + ".png")
        img.save(target)
        saved.append(target)
    with open(dev_out / "fonts.csv", "w") as f:
        f.write("font,height,ascent,descent,digit_px,ink_center_offset,width_0123456789\n")
        for r in font_rows:
            f.write(",".join(r) + "\n")
    shutil.rmtree(raw, ignore_errors=True)
    contact_sheet(device, saved, dev_out / "contact.png")
    return status, saved


def contact_sheet(device, paths, target, cols=6, cell=200):
    if not paths:
        return
    rows = (len(paths) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 16) + 20), "white")
    draw = ImageDraw.Draw(sheet)
    draw.text((4, 4), device, fill="black")
    for i, p in enumerate(paths):
        im = Image.open(p)
        im.thumbnail((cell - 4, cell - 4))
        x = (i % cols) * cell
        y = 20 + (i // cols) * (cell + 16)
        sheet.paste(im, (x + 2, y + 2))
        draw.text((x + 4, y + cell), p.stem, fill="red")
    sheet.save(target)


def main():
    key = sys.argv[1]
    sdk_bin = Path(shutil.which("monkeyc")).resolve().parent
    devices = [l.strip() for l in Path("tools/screen_devices.txt").read_text().splitlines()
               if l.strip() and not l.startswith("#")]
    if os.environ.get("SCREEN_DEVICES"):
        devices = os.environ["SCREEN_DEVICES"].split()
    OUT.mkdir(parents=True, exist_ok=True)
    xvfb = subprocess.Popen(["Xvfb", DISPLAY, "-screen", "0", "1600x1200x24"],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(2)
    results = []
    try:
        for d in devices:
            log(f"== {d}")
            status, saved = run_device(d, key, sdk_bin)
            log(f"   {status}, {len(saved)} screens")
            results.append((d, status, len(saved)))
    finally:
        xvfb.terminate()
    with open(OUT / "SUMMARY.md", "w") as f:
        f.write("# Screenshot tour\n\n")
        f.write(f"Commit: {os.environ.get('GITHUB_SHA', 'local')}\n\n")
        f.write("| Watch | Result | Screens |\n|---|---|---|\n")
        for d, status, n in results:
            f.write(f"| [{d}]({d}/contact.png) | {status} | {n} |\n")
        f.write("\n## Fonts (font, height, ascent, descent, measured digit px, ink center offset, width)\n\n")
        for d, _, _ in results:
            csv = OUT / d / "fonts.csv"
            if csv.exists():
                f.write(f"### {d}\n```\n{csv.read_text()}```\n")
    print((OUT / "SUMMARY.md").read_text())


if __name__ == "__main__":
    main()
