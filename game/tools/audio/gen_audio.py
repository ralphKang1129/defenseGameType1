"""효과음과 BGM을 코드로 합성한다 (표준 라이브러리만 사용). 사용: python3 gen_audio.py assets/audio"""
import math, random, struct, sys, wave, os

SR = 22050
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
os.makedirs(OUT, exist_ok=True)
random.seed(3)


def save(name, samples, vol=0.8):
    peak = max(1e-6, max(abs(s) for s in samples))
    data = b"".join(struct.pack("<h", int(max(-1, min(1, s / peak * vol)) * 32767)) for s in samples)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data)


def osc(shape, ph):
    if shape == "sine":
        return math.sin(ph * math.tau)
    if shape == "square":
        return 1.0 if (ph % 1.0) < 0.5 else -1.0
    if shape == "tri":
        return 4 * abs((ph % 1.0) - 0.5) - 1
    if shape == "saw":
        return 2 * (ph % 1.0) - 1
    return random.uniform(-1, 1)


def tone(f0, dur, shape="square", f1=None, attack=0.005, release=0.06, vol=1.0):
    n = int(SR * dur)
    f1 = f0 if f1 is None else f1
    out, ph = [], 0.0
    for i in range(n):
        t = i / n
        f = f0 + (f1 - f0) * t
        ph += f / SR
        env = min(1.0, i / max(1, attack * SR)) * min(1.0, (n - i) / max(1, release * SR))
        out.append(osc(shape, ph) * env * vol)
    return out


def seq(notes, gap=0.0):
    out = []
    for f, d, sh in notes:
        out += tone(f, d, sh) + [0.0] * int(SR * gap)
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] if i < len(t) else 0.0 for t in tracks) for i in range(n)]


def noise_burst(dur, lp=0.15, vol=1.0):
    out, y = [], 0.0
    n = int(SR * dur)
    for i in range(n):
        y += (random.uniform(-1, 1) - y) * lp
        out.append(y * (1 - i / n) ** 2 * vol)
    return out


C4, E4, G4, A4 = 261.63, 329.63, 392.0, 440.0
C5, E5, G5, A5, C6 = 523.25, 659.25, 783.99, 880.0, 1046.5

save("click", tone(900, 0.045, "square", 700, release=0.03), 0.5)
save("buy", seq([(988, 0.07, "square"), (1319, 0.14, "square")]), 0.6)
save("merge", seq([(C5, 0.07, "tri"), (E5, 0.07, "tri"), (G5, 0.07, "tri"), (C6, 0.2, "tri")]), 0.7)
save("combine", mix(tone(400, 0.35, "saw", 1600, release=0.12, vol=0.5), seq([(C6, 0.1, "sine"), (1318, 0.1, "sine"), (1568, 0.25, "sine")], 0)), 0.7)
save("shoot", tone(700, 0.05, "tri", 320, release=0.04), 0.35)
save("kill", mix(noise_burst(0.12, 0.25, 0.9), tone(260, 0.1, "sine", 120)), 0.55)
save("village_hit", mix(tone(140, 0.3, "saw", 55, release=0.2), noise_burst(0.2, 0.08, 0.6)), 0.9)
save("win", seq([(C5, 0.11, "square"), (E5, 0.11, "square"), (G5, 0.11, "square"), (C6, 0.32, "square")]), 0.6)
save("lose", seq([(G4, 0.18, "tri"), (E4, 0.18, "tri"), (C4, 0.45, "tri")]), 0.7)
save("boss", mix(tone(110, 0.9, "saw", 90, release=0.3, vol=0.8), tone(165, 0.9, "square", 120, release=0.3, vol=0.3)), 0.8)
save("seal", tone(1200, 0.35, "sine", 300, release=0.15), 0.6)
save("shield", mix(tone(500, 0.25, "tri", 900), tone(250, 0.25, "sine", 450)), 0.6)
save("reward", seq([(659, 0.08, "square"), (784, 0.08, "square"), (988, 0.08, "square"), (1319, 0.08, "square"), (1568, 0.3, "square")]), 0.6)
save("rebirth", mix(tone(220, 1.2, "sine", 880, release=0.5, vol=0.6), tone(330, 1.2, "tri", 1320, release=0.5, vol=0.4)), 0.7)


def song(name, bpm, chords, melody_pat, bass_pat, lead_shape, bars_per_chord=1, lead_vol=0.5):
    beat = 60.0 / bpm
    notes_per_bar = 8  # 8분음표
    step = beat / 2
    total = []
    for ch in chords:
        for b in range(bars_per_chord):
            bar = [0.0] * int(SR * step * notes_per_bar)
            for i in range(notes_per_bar):
                s0 = int(SR * step * i)
                m = melody_pat[i % len(melody_pat)]
                if m is not None:
                    t = tone(ch[m % len(ch)] * (2 if m >= len(ch) else 1), step * 0.9, lead_shape, release=0.05, vol=lead_vol)
                    for j, v in enumerate(t):
                        if s0 + j < len(bar): bar[s0 + j] += v
                bp = bass_pat[i % len(bass_pat)]
                if bp is not None:
                    t = tone(ch[0] / 2, step * 0.95, "tri", release=0.05, vol=0.7)
                    for j, v in enumerate(t):
                        if s0 + j < len(bar): bar[s0 + j] += v
            total += bar
    save(name, total, 0.45)


def triad(root, minor=False):
    return [root, root * (1.1892 if minor else 1.2599), root * 1.4983]

# 준비 BGM: 차분한 아르페지오 (Am F C G)
am, f_, c_, g_ = triad(220, True), triad(174.61), triad(261.63), triad(196)
song("bgm_prep", 96, [am, f_, c_, g_] * 2, [0, 1, 2, 1, 0, 1, 2, 4], [0, None, None, None, 0, None, None, None], "tri", 1, 0.55)
# 전투 BGM: 빠르고 긴장감 있는 단조
dm, bb, c2, a2 = triad(146.83, True), triad(233.08), triad(261.63), triad(220)
song("bgm_battle", 150, [dm, bb, c2, a2] * 2, [0, 2, 1, 2, 0, 2, 4, 2], [0, None, 0, None, 0, None, 0, None], "square", 1, 0.32)
print("audio ok")
