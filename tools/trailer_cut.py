"""Put the trailer together: python tools/trailer_cut.py <takes folder> <out.mp4> [height]
Picks each shot from the takes folder, lays the game's own sound over a synthesised drone, and evens out the loudness. No recorded music."""
import numpy as np, subprocess, sys, os, re, wave
R = 48000; FPS = 60
# shot, take, from (s), length (s), sound level (dB)
CUT = [("dark", 3, 0, 3, 0), ("back", 3, 0, 3, 0), ("snarl", 3, 0, 3, -2), ("loom", 3, 0, 3, 0), ("title", 3, 0, 3, 15), ("load", 11, 2.2, 5, -3), ("arm", 3, 0, 3, -2), ("club", 3, 0, 3, 0),
       ("pump", 8, 4.3, 4, -4), ("scream", 3, 0, 3, -1), ("skull", 3, 0, 3, 0), ("cold", 6, 2.8, 5, -4), ("low", 3, 0, 4, -2), ("gun", 3, 0, 3, -3), ("two", 3, 0, 3, -5), ("onehead", 3, 0, 3, -5), ("end", 3, 0, 6, 2)]
AT = {}; t = 0
for c in CUT: AT[c[0]] = t; t += c[3]
N = int(t * R); T = np.arange(N) / R; rng = np.random.default_rng(5)
def db(x): return 10 ** (x / 20)
def low(x, hz):      # smooth roll-off, done on the whole spectrum
    f = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(np.fft.rfft(x) / (1 + (f / hz) ** 4) ** 0.5, len(x))
def band(x, a, b): return low(x, b) - low(x, a)
def drone(seed):
    r = np.random.default_rng(seed); y = np.zeros(N)
    for hz, a in [(36.7, 1.0), (55.0, 0.8), (73.4, 0.55), (77.8, 0.35), (110.0, 0.22), (155.6, 0.10)]:
        wob = 1 + 0.5 * np.sin(2 * np.pi * r.uniform(0.05, 0.23) * T + r.uniform(0, 6)); ph = 2 * np.pi * hz * T + 1.4 * np.sin(2 * np.pi * r.uniform(0.07, 0.2) * T + r.uniform(0, 6)); y += a * wob * np.tanh(1.8 * np.sin(ph))
    hum = band(r.standard_normal(N), 90, 420); hum *= (0.6 + 0.4 * np.sin(2 * np.pi * 0.31 * T + r.uniform(0, 6))) / hum.std()
    return y / y.std() + 0.45 * hum
def level(points): x, y = zip(*points); return np.interp(T, x, y)
a = AT; hit = a["skull"] + 0.40
env = level([(0, 0), (1.5, 0.30), (6, 0.36), (9, 0.55), (11.95, 1.0), (12.0, 0), (15, 0), (15.6, 0.45), (20, 0.5), (26, 0.6), (30, 0.8), (32.5, 1.1), (hit - 0.005, 1.1), (hit + 0.01, 0), (36, 0), (36.4, 0.55), (41, 0.42), (45, 0.45), (48, 0.75), (53.9, 0.95), (54.05, 0.22), (59.0, 0.32), (59.05, 0), (60, 0)])
mix = np.stack([drone(1), drone(2)]) * env * 0.085
rise = band(rng.standard_normal(N), 500, 2600); rise *= level([(0, 0), (9.2, 0), (11.95, 1), (12, 0), (30.2, 0), (hit - 0.01, 0.8), (hit, 0), (60, 0)]) ** 2 * 0.05 / rise.std(); mix += rise
def add(s, y, gain, pan=0.0):
    i = int(s * R); n = min(len(y), N - i); mix[0, i:i + n] += y[:n] * gain * (1 - max(0, pan)); mix[1, i:i + n] += y[:n] * gain * (1 + min(0, pan))
def boom(): u = np.arange(int(1.8 * R)) / R; return np.sin(2 * np.pi * (34 * u + 46 * (1 - np.exp(-u * 7)) / 7)) * np.exp(-u * 2.6) * np.minimum(1, u * 400)
def creak(secs, a0, a1):      # stick and slip: clicks that hurry and slow, through a woody band
    n = int(secs * R); y = np.zeros(n); p = 0.0
    while p < secs - 0.02: y[int(p * R)] = rng.uniform(0.4, 1); p += 1 / (a0 + (a1 - a0) * np.sin(np.pi * p / secs)) * rng.uniform(0.75, 1.3)
    y = band(y, 260, 1500); return y / np.abs(y).max() * np.sin(np.pi * np.linspace(0, 1, n)) ** 0.7
def scrape(secs): n = int(secs * R); g = 0.5 + 0.5 * np.abs(low(rng.standard_normal(n), 14) * 25); y = band(rng.standard_normal(n), 900, 5200) * g; return y / np.abs(y).max() * np.sin(np.pi * np.linspace(0, 1, n)) ** 0.5
add(a["back"] + 0.35, creak(1.2, 18, 65), 0.20, -0.3); add(a["back"] + 1.7, creak(0.9, 25, 90), 0.17, 0.3); add(a["snarl"] + 0.65, creak(0.6, 25, 70), 0.10); add(a["club"] + 0.05, scrape(0.55), 0.13, -0.2)
for s, g in [(12.0, 0.3), (a["arm"] + 0.35, 0.55), (hit, 0.7), (a["gun"] + 2.85, 0.4), (a["onehead"] + 0.35, 0.5), (59.05, 0.5)]: add(s, boom(), g)
def sound(path, s, n): raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", str(s), "-t", str(n), "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(R), "-"], capture_output=True, check=True).stdout; return np.frombuffer(raw, "<f4").reshape(-1, 2).T.astype(float)
takes, out = sys.argv[1:3]; high = int(sys.argv[3]) if len(sys.argv) > 3 else 900; tmp = out + ".wav"
for n, k, s, d, g in CUT:
    x = sound(f"{takes}/{n}_{k}.mov", s, d + 0.1); m = min(x.shape[1], int((d + 0.06) * R), N - int(a[n] * R)); x = x[:, :m] * db(g); f = int(0.012 * R); x[:, :f] *= np.linspace(0, 1, f); e = int(0.06 * R); x[:, -e:] *= np.linspace(1, 0, e); i = int(a[n] * R); mix[:, i:i + m] += x
mix = np.tanh(mix * 1.1) / 1.1
with wave.open(tmp, "wb") as w: w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes((np.clip(mix, -1, 1).T * 32767).astype("<i2").tobytes())
m = subprocess.run(["ffmpeg", "-hide_banner", "-i", tmp, "-af", "loudnorm=I=-16:TP=-1.5:LRA=14:print_format=json", "-f", "null", "-"], capture_output=True, text=True).stderr; j = dict(re.findall(r'"(\w+)" : "([-\w.]+)"', m))
f = ""; args = []
for i, (n, k, s, d, g) in enumerate(CUT): args += ["-ss", str(s), "-t", str(d + 0.2), "-i", f"{takes}/{n}_{k}.mov"]; look = ",eq=gamma=1.12:saturation=1.05" if n in ("load", "pump", "cold") else ""; f += f"[{i}:v]fps={FPS},trim=end_frame={int(d * FPS)},setpts=PTS-STARTPTS,scale=-2:{high}:flags=lanczos:in_color_matrix=bt601:out_color_matrix=bt709:out_range=tv{look},setsar=1[v{i}];"
f += "".join(f"[v{i}]" for i in range(len(CUT))) + f"concat=n={len(CUT)}:v=1[v];[{len(CUT)}:a]loudnorm=I=-16:TP=-1.5:LRA=14:measured_I={j['input_i']}:measured_TP={j['input_tp']}:measured_LRA={j['input_lra']}:measured_thresh={j['input_thresh']}:offset={j['target_offset']}:linear=true,aresample=48000[a]"
subprocess.run(["ffmpeg", "-y", "-v", "error", *args, "-i", tmp, "-filter_complex", f, "-map", "[v]", "-map", "[a]", "-c:v", "libx264", "-crf", "18", "-preset", "fast", "-pix_fmt", "yuv420p", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out], check=True)
print("made", out, j)
