"""Drives a real update on the emulator: offline start, notice, download,
permission, cancel, install."""
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path

PACKAGE = "io.github.ghostkrampus.gecko_bible"
OUT = Path("e2e-out")
OUT.mkdir(exist_ok=True)
VERSION, BUILD = Path("serve/expected.txt").read_text().split()


def adb(*args):
    done = subprocess.run(["adb", *args], capture_output=True, text=True)
    return done.stdout + done.stderr


def nodes():
    adb("shell", "rm", "-f", "/sdcard/ui.xml")
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    try:
        root = ET.fromstring(adb("exec-out", "cat", "/sdcard/ui.xml"))
    except ET.ParseError:
        return []
    return list(root.iter("node"))


def label(node):
    return " ".join(filter(None, [node.get("text"), node.get("content-desc")]))


def shot(name):
    image = subprocess.run(["adb", "exec-out", "screencap", "-p"],
                           capture_output=True).stdout
    (OUT / f"{name}.png").write_bytes(image)


def find(pattern, system=False, timeout=180):
    """Waits for something on screen. system=True: Android's installer."""
    end = time.time() + timeout
    seen = []
    while time.time() < end:
        seen = nodes()
        for node in seen:
            installer = "packageinstaller" in node.get("package", "")
            if system and not installer:
                continue
            if re.search(pattern, label(node)):
                return node
        time.sleep(3)
    shot("failed")
    print("On screen:", [(n.get("package"), label(n)) for n in seen if label(n)])
    print(adb("logcat", "-d", "-t", "300", "flutter:V", "AndroidRuntime:E",
              "PackageInstaller:V", "ActivityTaskManager:I", "*:S"))
    sys.exit(f"Did not appear: {pattern}")


def present(pattern):
    return any(re.search(pattern, label(n)) for n in nodes())


def tap(node):
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.get("bounds")))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))
    time.sleep(2)


def launch():
    print(adb("shell", "am", "start", "-W", "-n", f"{PACKAGE}/.MainActivity"))


def installed_build():
    return re.search(r"versionCode=(\d+)",
                     adb("shell", "dumpsys", "package", PACKAGE))[1]


def step(text):
    print(f"=== {text}", flush=True)


server = subprocess.Popen([sys.executable, "tool/e2e/serve.py", "serve"])
step("install the older build")
print(adb("install", "-r", "old.apk"))
assert installed_build() == "1"
adb("logcat", "-c")

step("starts with no network at all")
adb("shell", "cmd", "connectivity", "airplane-mode", "enable")
time.sleep(5)
launch()
find("Genesis", timeout=420)
time.sleep(8)
assert not present("is ready"), "offered an update while offline"
shot("1-offline")
adb("shell", "am", "force-stop", PACKAGE)

step("back online, the update is announced")
adb("shell", "cmd", "connectivity", "airplane-mode", "disable")
time.sleep(20)
launch()
button = find("Download and install")
shot("2-announced")

step("download, then Android asks for permission")
tap(button)
allow = find("Allow from this source")
shot("3-permission")
tap(allow)
adb("shell", "input", "keyevent", "KEYCODE_BACK")
install = find(r"^Install$")
shot("4-allowed")

step("cancel Android's confirmation")
tap(install)
cancel = find(r"(?i)^cancel$", system=True)
shot("5-confirm")
tap(cancel)
find("Install cancelled")
shot("6-cancelled")

step("install for real")
tap(find(r"^Install$"))
tap(find(r"(?i)^(update|install)$", system=True))
end = time.time() + 180
while installed_build() != BUILD and time.time() < end:
    time.sleep(3)
shot("7-after-install")
assert installed_build() == BUILD, f"still build {installed_build()}"

step("the new version opens and offers nothing")
time.sleep(3)
launch()
find("Genesis", timeout=420)
time.sleep(10)
assert not present("Download and install|is ready"), "still offering"
shot("8-updated")

crashes = adb("logcat", "-d", "AndroidRuntime:E", "*:S")
if PACKAGE in crashes:
    print(crashes)
    sys.exit("The app crashed during the test")
server.terminate()
step(f"updated from build 1 to build {BUILD}")
