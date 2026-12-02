"""Builds the seamless ambience loops in Assets/Audio/Ambience/ from the "150+ Free RPG Sounds"
pack. Usage: python tools/build_ambience.py "<path to 150+ Free RPG Sounds>"
Each loop = pack clips joined, optionally filtered, then the tail is cross-faded into the head so
the loop point does not click. Needs ffmpeg on PATH and numpy."""
import glob, os, subprocess, sys
import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Assets", "Audio", "Ambience")

# id -> (clip prefixes, ffmpeg filter chain, crossfade seconds, target peak 0-1)
LOOPS = {
    "town":     (["Town_ambience_*#1-", "Town_ambience_*#3-"], "", 1.0, 0.5),
    "forest":   (["Forest_ambience_*#1-", "Forest_ambience_*#2-"], "", 1.0, 0.5),
    "wind":     (["Forest_ambience_*#3-", "Forest_ambience_*#4-"], "lowpass=f=1400,asetrate=38000,aresample=44100", 1.0, 0.5),
    "wind_deep":(["Forest_ambience_*#2-", "Forest_ambience_*#4-"], "lowpass=f=900,asetrate=33000,aresample=44100", 1.0, 0.5),
    "cave":     (["Cave_ambience_*#1-"], "", 1.5, 0.5),
    "fire":     (["Campfire_*#1-", "Campfire_*#2-", "Campfire_*#3-"], "", 0.5, 0.5),
    "river":    (["River_flow_*#1-", "River_flow_*#2-", "River_flow_*#3-", "River_flow_*#4-"], "", 0.4, 0.5),
    "night":    (["Night_ambience_*#1-", "Night_ambience_*#2-"], "", 1.0, 0.5),
}

def decode(path, af=""):
    cmd = ["ffmpeg", "-v", "error", "-i", path] + (["-af", af] if af else []) + ["-f", "f32le", "-ac", "2", "-ar", str(SR), "-"]
    return np.frombuffer(subprocess.run(cmd, capture_output=True, check=True).stdout, dtype=np.float32).reshape(-1, 2)

def make_loop(clips, af, xf_s, peak):
    data = np.concatenate([decode(c, af) for c in clips])
    xf = min(int(xf_s * SR), len(data) // 3)
    body, tail = data[:-xf].copy(), data[-xf:]
    fade = np.linspace(0.0, 1.0, xf)[:, None]
    body[:xf] = body[:xf] * fade + tail * (1.0 - fade)  # tail flows into the start
    m = float(np.abs(body).max())
    return body * (peak / m if m > 0 else 1.0)

def main() -> None:
    pack = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for name, (prefixes, af, xf_s, peak) in LOOPS.items():
        clips = []
        for p in prefixes:
            hits = sorted(h for h in glob.glob(os.path.join(pack, p + "*.mp3")))
            if not hits:
                raise SystemExit("missing clip for " + p)
            clips.append(hits[0])
        loop = make_loop(clips, af, xf_s, peak)
        raw = os.path.join(OUT, name + ".f32")
        loop.astype(np.float32).tofile(raw)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", raw,
                        "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, name + ".ogg")], check=True)
        os.remove(raw)
        print(name, round(len(loop) / SR, 1), "s")

if __name__ == "__main__":
    main()
