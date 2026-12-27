# SPDX-FileCopyrightText: 2026 Linus Jahn <lnj@kaidan.im>
# SPDX-License-Identifier: CC0-1.0
"""Controls the desktop; several commands can be chained with "--".

shot [file] | click X Y | rclick X Y | dclick X Y | move X Y | drag X1 Y1 X2 Y2 | scroll X Y N
type TEXT | key ctrl+v | sleep S | tree [title regex] | wins | res W H
"""
import ctypes, sys, time
ctypes.windll.shcore.SetProcessDpiAwareness(2)
sys.stdout.reconfigure(encoding="utf-8")
import pyautogui as p
p.FAILSAFE = False
p.PAUSE = 0.1


def type_text(text):
    from pywinauto.keyboard import send_keys
    special = {c: "{%s}" % c for c in "+^%~(){}[]"}
    send_keys("".join(special.get(c, c) for c in text), with_spaces=True, vk_packet=True, pause=0.02)


def tree(rx=".*Kaidan.*"):
    from pywinauto import Desktop
    for w in Desktop(backend="uia").windows(title_re=rx):
        print("WINDOW", w.window_text(), w.rectangle())
        for e in w.descendants():
            r = e.rectangle()
            i = e.element_info
            if r.width() and (i.name or i.control_type in ("Edit", "Button")):
                print(f"{i.control_type:12} ({r.mid_point().x},{r.mid_point().y}) {r.width()}x{r.height()} {i.name!r}{'' if e.is_enabled() else ' disabled'}")


def wins():
    from pywinauto import Desktop
    for w in Desktop(backend="win32").windows():
        if w.is_visible() and w.window_text():
            print(w.process_id(), w.class_name(), repr(w.window_text()), w.rectangle())


def res(w, h):
    import win32api, win32con
    m = win32api.EnumDisplaySettings(None, win32con.ENUM_CURRENT_SETTINGS)
    m.PelsWidth, m.PelsHeight = int(w), int(h)
    m.Fields = win32con.DM_PELSWIDTH | win32con.DM_PELSHEIGHT
    print("result", win32api.ChangeDisplaySettings(m, 0), p.size())


def run(c, *a):
    n = [int(x) for x in a] if c in ("click", "rclick", "dclick", "move", "drag", "scroll") else a
    if c == "shot":
        import mss, mss.tools
        with mss.mss() as s:
            i = s.grab(s.monitors[0])
            mss.tools.to_png(i.rgb, i.size, output=a[0] if a else r"C:\shot.png")
    elif c == "click": p.click(*n)
    elif c == "rclick": p.rightClick(*n)
    elif c == "dclick": p.doubleClick(*n)
    elif c == "move": p.moveTo(*n, duration=0.2)
    elif c == "drag": p.moveTo(n[0], n[1]); p.dragTo(n[2], n[3], duration=1, button="left")
    elif c == "scroll": p.moveTo(n[0], n[1]); p.scroll(n[2])
    elif c == "type": type_text(a[0])
    elif c == "key": p.hotkey(*a[0].split("+"))
    elif c == "sleep": time.sleep(float(a[0]))
    elif c == "tree": tree(*a)
    elif c == "wins": wins()
    elif c == "res": res(*a)
    else: sys.exit(__doc__)


cmd = []
for x in sys.argv[1:] + ["--"]:
    if x == "--":
        if cmd: run(*cmd)
        cmd = []
    else:
        cmd.append(x)
