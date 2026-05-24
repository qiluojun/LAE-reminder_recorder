#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
blocker_PC - 夜间娱乐阻断程序
依赖：pip install psutil pywin32
运行：pythonw blocker.py（隐藏控制台）或 python blocker.py（调试）
"""

import json
import os
import sys
import winreg
import ctypes
import tkinter as tk
import tkinter.font as tkfont
import psutil
from datetime import datetime, time, timedelta
from typing import Optional

# pywin32 可选，缺失时退回 ctypes
try:
    import win32gui
    _HAS_WIN32GUI = True
except ImportError:
    _HAS_WIN32GUI = False

# 检查是否包含强制阻断参数
FORCE_BLOCK = "--force" in sys.argv

# ─────────────────────────────────────────────────────────
# 常量
# ─────────────────────────────────────────────────────────
APP_NAME         = "BlockerPC"
CONFIG_PATH      = os.path.join(os.path.dirname(os.path.abspath(__file__)), "config.json")
GRACE_SECONDS    = 15
CHECK_INTERVAL_MS = 15_000   # 巡检间隔（毫秒）
KEEP_TOP_MS      = 3_000     # 阻断窗口强制置顶间隔（毫秒）

WARNING_TEXT = "夜深了，该休息了！\n继续看会失控的！"

# ─────────────────────────────────────────────────────────
# 配置加载
# ─────────────────────────────────────────────────────────

def load_config() -> dict:
    with open(CONFIG_PATH, "r", encoding="utf-8") as f:
        return json.load(f)

# ─────────────────────────────────────────────────────────
# 时间判断（支持跨天）
# ─────────────────────────────────────────────────────────

def _parse_time(s: str) -> time:
    h, m = map(int, s.split(":"))
    return time(h, m)

def is_in_block_period(schedule: dict) -> bool:
    now   = datetime.now().time().replace(second=0, microsecond=0)
    start = _parse_time(schedule["block_start_time"])
    end   = _parse_time(schedule["block_end_time"])

    if start == end:
        return False
    if start < end:
        return start <= now <= end
    else:                         # 跨天，如 22:30 → 06:00
        return now >= start or now <= end

# ─────────────────────────────────────────────────────────
# 进程检测
# ─────────────────────────────────────────────────────────

def check_processes(schedule: dict) -> bool:
    blacklist = {p.lower() for p in schedule.get("blacklisted_processes", [])}
    if not blacklist:
        return False
    for proc in psutil.process_iter(["name"]):
        try:
            name = (proc.info["name"] or "").lower()
            if name in blacklist:
                return True
        except (psutil.NoSuchProcess, psutil.AccessDenied):
            pass
    return False

# ─────────────────────────────────────────────────────────
# 前台窗口标题检测
# ─────────────────────────────────────────────────────────

def _get_foreground_title() -> str:
    if _HAS_WIN32GUI:
        hwnd = win32gui.GetForegroundWindow()
        return win32gui.GetWindowText(hwnd)
    # ctypes 回退
    user32 = ctypes.windll.user32
    hwnd   = user32.GetForegroundWindow()
    length = user32.GetWindowTextLengthW(hwnd)
    if not length:
        return ""
    buf = ctypes.create_unicode_buffer(length + 1)
    user32.GetWindowTextW(hwnd, buf, length + 1)
    return buf.value

def check_keywords(schedule: dict) -> bool:
    keywords = schedule.get("blacklisted_keywords", [])
    if not keywords:
        return False
    title = _get_foreground_title().lower()
    return any(kw.lower() in title for kw in keywords)

# ─────────────────────────────────────────────────────────
# 开机自启（注册表 HKCU\...\Run）
# ─────────────────────────────────────────────────────────

def setup_autostart() -> None:
    try:
        script = os.path.abspath(__file__)
        # 优先用 pythonw.exe 隐藏控制台
        exe = sys.executable.replace("python.exe", "pythonw.exe")
        if not os.path.isfile(exe):
            exe = sys.executable
        cmd = f'"{exe}" "{script}"'
        key = winreg.OpenKey(
            winreg.HKEY_CURRENT_USER,
            r"Software\Microsoft\Windows\CurrentVersion\Run",
            0, winreg.KEY_SET_VALUE,
        )
        winreg.SetValueEx(key, APP_NAME, 0, winreg.REG_SZ, cmd)
        winreg.CloseKey(key)
    except Exception as exc:
        print(f"[autostart] 写入注册表失败：{exc}", file=sys.stderr)

# ─────────────────────────────────────────────────────────
# 全屏阻断窗口
# ─────────────────────────────────────────────────────────

class BlockerWindow:
    """全屏黑色置顶阻断窗口，只有一个缓冲按钮，无其他退出通道。"""

    def __init__(self, parent: tk.Tk, on_grace: callable):
        self._on_grace = on_grace
        self.win = tk.Toplevel(parent)
        self._build()
        self._keep_on_top()   # 启动持续置顶循环

    def _build(self) -> None:
        w  = self.win
        sw = w.winfo_screenwidth()
        sh = w.winfo_screenheight()
        win_w = int(sw * 0.85)
        win_h = int(sh * 0.85)
        x = (sw - win_w) // 2
        y = (sh - win_h) // 2

        w.title("注意")
        w.configure(bg="black")
        w.geometry(f"{win_w}x{win_h}+{x}+{y}")
        w.resizable(False, False)
        w.attributes("-topmost", True)
        w.protocol("WM_DELETE_WINDOW", self._on_click)  # X 按钮等同于缓冲按钮

        # 拦截 Escape（Alt-F4 由 WM_DELETE_WINDOW 覆盖）
        w.bind("<Escape>", lambda _: "break")

        big_font = tkfont.Font(family="Microsoft YaHei", size=28, weight="bold")
        btn_font = tkfont.Font(family="Microsoft YaHei", size=14)

        tk.Label(
            w, text=WARNING_TEXT,
            font=big_font, fg="white", bg="black", justify="center",
        ).pack(expand=True, pady=(40, 20))

        tk.Button(
            w,
            text=f"给我 {GRACE_SECONDS} 秒钟关闭程序",
            font=btn_font, fg="#111111", bg="#dddddd",
            activebackground="#bbbbbb",
            padx=24, pady=10, relief="flat", cursor="hand2",
            command=self._on_click,
        ).pack(pady=(0, 30))

        w.focus_force()

    def _keep_on_top(self) -> None:
        """每秒重新置顶，防止被其他窗口遮挡。"""
        if not self.alive():
            return
        self.win.attributes("-topmost", True)
        self.win.lift()
        self.win.after(KEEP_TOP_MS, self._keep_on_top)

    def _on_click(self) -> None:
        self.win.grab_release()
        self.win.destroy()
        self._on_grace()

    def alive(self) -> bool:
        try:
            return bool(self.win.winfo_exists())
        except tk.TclError:
            return False

# ─────────────────────────────────────────────────────────
# 主应用
# ─────────────────────────────────────────────────────────

class BlockerApp:
    def __init__(self):
        self.root = tk.Tk()
        self.root.withdraw()   # 主窗口不显示

        self.config: Optional[dict]          = None
        self.grace_until: Optional[datetime] = None
        self.blocker: Optional[BlockerWindow] = None

        self._reload_config()
        setup_autostart()
        self._tick()           # 启动首次巡检，并注册定时循环

        self.root.mainloop()

    # ── 配置 ──────────────────────────────────────────────

    def _reload_config(self) -> None:
        try:
            self.config = load_config()
        except Exception as exc:
            print(f"[config] 加载失败：{exc}", file=sys.stderr)
            self.config = {"schedules": []}

    # ── 巡检循环 ───────────────────────────────────────────

    def _tick(self) -> None:
        self._check()
        self.root.after(CHECK_INTERVAL_MS, self._tick)

    def _check(self) -> None:
        # 阻断窗口已在显示中
        if self.blocker and self.blocker.alive():
            return
        # 处于缓冲期
        if self.grace_until and datetime.now() < self.grace_until:
            return

        schedules = (self.config or {}).get("schedules", [])
        for schedule in schedules:
            if not FORCE_BLOCK and not is_in_block_period(schedule):
                continue
            if check_processes(schedule) or check_keywords(schedule):
                self._show_blocker()
                return

    def _show_blocker(self) -> None:
        # 记录当前前台窗口句柄，关闭阻断窗口后归还焦点
        self._prev_hwnd = ctypes.windll.user32.GetForegroundWindow()
        self.blocker = BlockerWindow(self.root, self._start_grace)

    def _start_grace(self) -> None:
        """缓冲期开始：归还焦点给原窗口，暂停监控 GRACE_SECONDS 秒。"""
        hwnd = getattr(self, "_prev_hwnd", None)
        if hwnd:
            try:
                ctypes.windll.user32.SetForegroundWindow(hwnd)
            except Exception:
                pass
        self.grace_until = datetime.now() + timedelta(seconds=GRACE_SECONDS)
        self.blocker = None


# ─────────────────────────────────────────────────────────
# 入口
# ─────────────────────────────────────────────────────────

if __name__ == "__main__":
    BlockerApp()
