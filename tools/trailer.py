"""Film trailer shots: python tools/trailer.py film <out folder> <shot[:seed],...> [WxH] [--jobs N]
Each shot becomes <out>/<shot>_<seed>.avi (picture and sound), trimmed to where the shot starts, as <shot>_<seed>.mp4."""
import subprocess, sys, os, re, json
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__)); PROJECT = os.path.join(HERE, "..", "godot")
MAIN = subprocess.check_output(["git", "-C", HERE, "worktree", "list", "--porcelain"], text=True).split("\n")[0][9:]
GODOT = os.environ.get("GODOT") or os.path.join(MAIN, "godot", "build", "godot", "Godot_v4.7-stable_win64_console.exe")
def film(out, take, size):
    shot, _, seed = take.partition(":"); seed = seed or "3"; name = f"{shot}_{seed}"; raw = os.path.join(out, name + "_raw.avi")
    try: r = subprocess.run([GODOT, "--path", PROJECT, "--position", "6000,6000", "--resolution", size, "--write-movie", raw, "--fixed-fps", "60", "--quit-after", "2600", "res://trailer/film.tscn", "--", "hide", shot, seed], capture_output=True, text=True, errors="replace", timeout=900); log = r.stdout + r.stderr
    except subprocess.TimeoutExpired as e: log = "TIMEOUT\n" + (e.stdout if isinstance(e.stdout, str) else (e.stdout or b"").decode(errors="replace"))
    open(os.path.join(out, name + ".log"), "w", encoding="utf8").write(log)
    a = re.search(r"START (\d+)", log); b = re.search(r"END (\d+)", log); bad = [l for l in log.split("\n") if "SCRIPT ERROR" in l or "Parse Error" in l]
    if not a or not b: return f"{name}: FAILED {bad[:3]}"
    s, e = int(a[1]) / 60, int(b[1]) / 60
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{s:.4f}", "-t", f"{e - s:.4f}", "-i", raw, "-c:v", "libx264", "-crf", "10", "-preset", "fast", "-pix_fmt", "yuv420p", "-c:a", "pcm_s16le", os.path.join(out, name + ".mov")], check=True); os.remove(raw)
    return f"{name}: {e - s:.2f} s, {len(bad)} script errors {bad[:2]}"
def out_of_sight():
    """Godot's --headless draws nothing, so run this script again on a Windows desktop nobody is looking at; the windows open there."""
    import ctypes, msvcrt; from ctypes import wintypes as w
    class Start(ctypes.Structure): _fields_ = [("cb", w.DWORD), ("r1", w.LPWSTR), ("desk", w.LPWSTR), ("title", w.LPWSTR), *[(n, w.DWORD) for n in ("x", "y", "xs", "ys", "xc", "yc", "fill", "flags")], ("show", w.WORD), ("n2", w.WORD), ("r2", ctypes.c_void_p), ("i", w.HANDLE), ("o", w.HANDLE), ("e", w.HANDLE)]
    class Info(ctypes.Structure): _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE), ("pid", w.DWORD), ("tid", w.DWORD)]
    u = ctypes.WinDLL("user32", use_last_error=True); k = ctypes.WinDLL("kernel32", use_last_error=True); u.CreateDesktopW.restype = w.HANDLE; u.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]; k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]; k.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
    if not u.CreateDesktopW("trailer_film", None, None, 0, 0x10000000, None): raise ctypes.WinError(ctypes.get_last_error())
    out = msvcrt.get_osfhandle(sys.stdout.fileno()); err = msvcrt.get_osfhandle(sys.stderr.fileno()); os.set_handle_inheritable(out, True); os.set_handle_inheritable(err, True)
    st = Start(desk="trailer_film", flags=0x100, i=None, o=out, e=err); st.cb = ctypes.sizeof(st); pi = Info(); line = ctypes.create_unicode_buffer(subprocess.list2cmdline([sys.executable, "-u", *sys.argv])); os.environ["TRAILER_HIDDEN"] = "1"
    if not k.CreateProcessW(None, line, None, None, True, 0x08000000, None, None, ctypes.byref(st), ctypes.byref(pi)): raise ctypes.WinError(ctypes.get_last_error())
    k.WaitForSingleObject(pi.process, 0xFFFFFFFF); code = w.DWORD(); k.GetExitCodeProcess(pi.process, ctypes.byref(code)); sys.exit(code.value)
if __name__ == "__main__":
    if os.name == "nt" and not os.environ.get("TRAILER_HIDDEN"): out_of_sight()
    a = sys.argv; out = a[2]; os.makedirs(out, exist_ok=True); size = next((x for x in a[4:] if "x" in x), "1600x900"); jobs = int(a[a.index("--jobs") + 1]) if "--jobs" in a else 3
    # the film size and quality are project settings; an override file sets them for this run only
    cfg = os.path.join(PROJECT, "override.cfg"); w, h = size.split("x"); open(cfg, "w").write(f"[display]\n\nwindow/size/viewport_width={w}\nwindow/size/viewport_height={h}\nwindow/size/borderless=true\n\n[rendering]\n\ncamera/depth_of_field/depth_of_field_bokeh_quality=3\n\n[editor]\n\nmovie_writer/video_quality=0.95\n")
    with ThreadPoolExecutor(jobs) as pool:
        for line in pool.map(lambda t: film(out, t, size), a[3].split(",")): print(line, flush=True)
    os.remove(cfg)
