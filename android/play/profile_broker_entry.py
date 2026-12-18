"""Collect package-only Android frame timings around one manually performed transition."""
import argparse
import csv
import io
import re
import subprocess

PACKAGE = "com.otisexecutionsystems.chaseingreen"


def parse_frames(output):
    for section in output.split("---PROFILEDATA---")[1::2]:
        for row in csv.DictReader(io.StringIO(section.strip())):
            if row.get("Flags") != "0":
                continue
            times = [int(row[k]) for k in ("IntendedVsync", "AnimationStart", "DrawStart",
                                            "SyncQueued", "FrameCompleted")]
            if times == sorted(times) and times[-1] < 2**63 - 1:
                start, animation, draw, sync, completed = times
                yield [(completed - start) / 1e6, (draw - animation) / 1e6, (sync - draw) / 1e6]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", default="adb")
    args = parser.parse_args()

    def shell(*command):
        return subprocess.check_output([args.adb, "-d", "shell", *command], text=True)

    def check_focus():
        if not any("mCurrentFocus" in line and PACKAGE + "/" in line
                   for line in shell("dumpsys", "window").splitlines()):
            raise SystemExit("Bring ChaseINGreen to the foreground on the physical device.")

    input("Center Kraken and press Enter when ready. ")
    check_focus()
    shell("dumpsys", "gfxinfo", PACKAGE, "reset")
    input("Tap Kraken once. After the animation settles, press Enter without navigating. ")
    check_focus()
    output = shell("dumpsys", "gfxinfo", PACKAGE, "framestats")
    for line in output.splitlines():
        if re.match(r"^(Total frames rendered|Janky frames|95th percentile|Number Slow UI thread):", line.strip()):
            print(line.strip())
    frames = list(parse_frames(output))
    if not frames:
        raise SystemExit("No complete frame samples. Repeat the transition.")
    for label, values in (("First", frames[0]), ("Longest", max(frames))):
        print(f"{label} frame {values[0]:.1f} ms, animation through layout {values[1]:.1f} ms, "
              f"draw to queue {values[2]:.1f} ms")


if __name__ == "__main__":
    main()
