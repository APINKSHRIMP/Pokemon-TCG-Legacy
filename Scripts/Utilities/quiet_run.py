"""Runs Godot without getting in anybody's way: on an invisible Windows desktop, muted, at low priority.

    python Scripts/Utilities/quiet_run.py <any Godot arguments>

Nothing shows on either monitor, no window takes the keyboard, and pictures come out as usual. Point APPDATA
at a temporary folder first, as for any other run. Stopping this script stops the game it started.
"""
import ctypes
import msvcrt
import os
import subprocess
import sys
from ctypes import wintypes

GODOT = "C:/Godot/Godot_v4.6.1-stable_win64_console.exe"
PROJECT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DESKTOP = "GodotTests"
GENERIC_ALL = 0x10000000
CREATE_SUSPENDED = 0x4
BELOW_NORMAL = 0x4000
USE_STD_HANDLES = 0x100
KILL_ON_JOB_CLOSE = 0x2000
EXTENDED_LIMITS = 9
GPU_BELOW_NORMAL = 1
FOREVER = 0xFFFFFFFF


class StartupInfo(ctypes.Structure):
    _fields_ = [("cb", wintypes.DWORD), ("reserved", wintypes.LPWSTR), ("desktop", wintypes.LPWSTR), ("title", wintypes.LPWSTR),
                ("x", wintypes.DWORD), ("y", wintypes.DWORD), ("w", wintypes.DWORD), ("h", wintypes.DWORD),
                ("columns", wintypes.DWORD), ("rows", wintypes.DWORD), ("fill", wintypes.DWORD), ("flags", wintypes.DWORD),
                ("show", wintypes.WORD), ("reserved2", wintypes.WORD), ("reserved3", ctypes.c_void_p),
                ("stdin", wintypes.HANDLE), ("stdout", wintypes.HANDLE), ("stderr", wintypes.HANDLE)]


class ProcessInfo(ctypes.Structure):
    _fields_ = [("process", wintypes.HANDLE), ("thread", wintypes.HANDLE), ("pid", wintypes.DWORD), ("tid", wintypes.DWORD)]


class JobLimits(ctypes.Structure):
    _fields_ = [("process_time", ctypes.c_int64), ("job_time", ctypes.c_int64), ("flags", wintypes.DWORD), ("min_set", ctypes.c_size_t),
                ("max_set", ctypes.c_size_t), ("active", wintypes.DWORD), ("affinity", ctypes.c_size_t), ("priority", wintypes.DWORD),
                ("scheduling", wintypes.DWORD), ("io", ctypes.c_uint64 * 6), ("process_memory", ctypes.c_size_t),
                ("job_memory", ctypes.c_size_t), ("peak_process", ctypes.c_size_t), ("peak_job", ctypes.c_size_t)]


def main():
    args = sys.argv[1:]
    if "--path" not in args:
        args = ["--path", PROJECT] + args
    if "--headless" not in args:
        args = ["--audio-driver", "Dummy", "--max-fps", "60"] + args

    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    user = ctypes.WinDLL("user32", use_last_error=True)
    kernel.CreateJobObjectW.restype = wintypes.HANDLE
    kernel.AssignProcessToJobObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]
    kernel.SetInformationJobObject.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
    user.CreateDesktopW.restype = wintypes.HANDLE
    user.CreateDesktopW.argtypes = [wintypes.LPCWSTR, wintypes.LPCWSTR, ctypes.c_void_p, wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p]
    if not user.CreateDesktopW(DESKTOP, None, None, 0, GENERIC_ALL, None):
        sys.exit("quiet_run: no desktop (%d)" % ctypes.get_last_error())

    info = StartupInfo()
    info.cb = ctypes.sizeof(info)
    info.desktop = "WinSta0\\" + DESKTOP
    info.flags = USE_STD_HANDLES
    for number, name in enumerate(("stdin", "stdout", "stderr")):
        handle = msvcrt.get_osfhandle(number)
        os.set_handle_inheritable(handle, True)
        setattr(info, name, handle)

    job = kernel.CreateJobObjectW(None, None)
    limits = JobLimits()
    limits.flags = KILL_ON_JOB_CLOSE
    kernel.SetInformationJobObject(job, EXTENDED_LIMITS, ctypes.byref(limits), ctypes.sizeof(limits))

    started = ProcessInfo()
    command = ctypes.create_unicode_buffer(subprocess.list2cmdline([GODOT] + args))
    if not kernel.CreateProcessW(None, command, None, None, True, CREATE_SUSPENDED | BELOW_NORMAL, None, PROJECT,
                                 ctypes.byref(info), ctypes.byref(started)):
        sys.exit("quiet_run: Godot did not start (%d)" % ctypes.get_last_error())
    kernel.AssignProcessToJobObject(job, started.process)
    try:
        ctypes.WinDLL("gdi32").D3DKMTSetProcessSchedulingPriorityClass(wintypes.HANDLE(started.process), GPU_BELOW_NORMAL)
    except AttributeError:
        pass
    kernel.ResumeThread(started.thread)
    kernel.WaitForSingleObject(started.process, FOREVER)
    code = wintypes.DWORD()
    kernel.GetExitCodeProcess(started.process, ctypes.byref(code))
    sys.exit(code.value)


if __name__ == "__main__":
    main()
