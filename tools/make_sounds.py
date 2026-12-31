"""用代码合成全部音效，输出到 assets/sounds。改完重新运行：python3 tools/make_sounds.py"""
import pathlib
import wave

import numpy as np

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "sounds"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds):
    return rng.uniform(-1, 1, int(RATE * seconds))


def smooth(x, n):
    """简单低通：滑动平均。"""
    return np.convolve(x, np.ones(n) / n, mode="same")


def decay(seconds, speed):
    return np.exp(-t(seconds) * speed)


def tone(seconds, start, end=None):
    end = start if end is None else end
    freq = np.linspace(start, end, int(RATE * seconds))
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE)


def clank(seconds, base, speed):
    """金属声：几个不成倍数的频率叠在一起。"""
    out = sum(np.sin(2 * np.pi * base * r * t(seconds) + i) * np.exp(-t(seconds) * speed * (1 + i * 0.4))
              for i, r in enumerate([1.0, 1.51, 2.27, 3.13, 4.41]))
    return out / 5 + noise(seconds) * decay(seconds, 60) * 0.5


def place(total, parts):
    out = np.zeros(int(RATE * total))
    for at, sound in parts:
        i = int(at * RATE)
        n = min(len(sound), len(out) - i)
        out[i:i + n] += sound[:n]
    return out


def loop(x, fade=0.25):
    """首尾交叉淡化，循环播放时听不出接缝。"""
    n = int(RATE * fade)
    ramp = np.linspace(0, 1, n)
    head = x[:n] * ramp + x[-n:] * (1 - ramp)
    return np.concatenate([head, x[n:-n]])


def save(name, x, peak=0.8):
    x = x / max(1e-6, np.abs(x).max()) * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype(np.int16).tobytes())


def groan(seconds, low, high):
    time = t(seconds)
    pitch = low + (high - low) * np.sin(np.pi * time / seconds) + 6 * np.sin(2 * np.pi * 5 * time)
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    voice = sum(np.sin(phase * k) / k for k in range(1, 9))
    rough = 1 + 0.5 * smooth(noise(seconds), 60) * 8
    return smooth(voice * rough, 9) * np.sin(np.pi * time / seconds) ** 0.6 + smooth(noise(seconds), 14) * 0.25 * np.sin(np.pi * time / seconds)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    save("tap", tone(0.06, 900, 600) * decay(0.06, 60), 0.4)
    save("swing", smooth(noise(0.22), 7) * np.sin(np.pi * t(0.22) / 0.22) ** 2, 0.5)
    save("hit", place(0.25, [(0, tone(0.2, 170, 60) * decay(0.2, 22)), (0, smooth(noise(0.12), 5) * decay(0.12, 40) * 1.4)]))
    save("clank", clank(0.35, 520, 14), 0.6)
    save("break", place(0.7, [(0, clank(0.4, 330, 10)), (0.05, noise(0.3) * decay(0.3, 14) * 0.7), (0.14, clank(0.4, 610, 12)), (0.25, clank(0.4, 450, 10) * 0.7)]))
    save("pickup", place(0.3, [(0, tone(0.12, 660) * decay(0.12, 20)), (0.08, tone(0.2, 990) * decay(0.2, 16))]), 0.5)
    save("weld", noise(0.5) * (np.sin(2 * np.pi * 47 * t(0.5)) > -0.2) * np.sin(np.pi * t(0.5) / 0.5), 0.4)
    save("nail", place(0.16, [(0, noise(0.05) * decay(0.05, 70)), (0.0, tone(0.14, 320, 90) * decay(0.14, 35))]), 0.7)
    save("shotgun", place(0.6, [(0, noise(0.5) * decay(0.5, 13)), (0, tone(0.4, 120, 40) * decay(0.4, 12) * 1.5)]), 0.9)
    save("flame", smooth(noise(0.3), 12) * np.sin(np.pi * t(0.3) / 0.3), 0.5)
    save("zap", np.sign(tone(0.3, 1400, 200)) * noise(0.3) * decay(0.3, 9), 0.6)
    save("hurt", groan(0.28, 230, 150), 0.7)
    save("groan1", groan(1.3, 70, 105), 0.6)
    save("car_hit", place(0.5, [(0, clank(0.45, 130, 9)), (0, tone(0.3, 90, 45) * decay(0.3, 12) * 1.4)]), 0.8)
    save("step", smooth(noise(0.09), 16) * decay(0.09, 45), 0.35)
    save("win", place(1.6, [(i * 0.16, tone(0.9, f) * decay(0.9, 4) + tone(0.9, f * 2) * decay(0.9, 6) * 0.3) for i, f in enumerate([392, 494, 587, 784])]), 0.6)
    save("lose", place(1.6, [(i * 0.28, tone(0.9, f, f * 0.97) * decay(0.9, 4)) for i, f in enumerate([330, 277, 220])]), 0.6)
    save("horde", place(2.2, [(0, groan(1.8, 60, 95)), (0.2, groan(1.7, 82, 130)), (0.45, groan(1.5, 50, 84))]), 0.8)
    time = t(4.0)
    save("engine", loop(smooth(np.sign(np.sin(2 * np.pi * 42 * time)) * (1 + 0.3 * smooth(noise(4.0), 40) * 6), 30) + smooth(noise(4.0), 50) * 1.2), 0.5)
    gust = 0.5 + 0.5 * np.sin(2 * np.pi * time / 4.0)
    save("wind", loop(smooth(noise(4.0), 45) * (0.5 + gust)), 0.4)
    # 虫鸣单独一条（见 mix_sounds.py），尸潮要来的时候才停得下来。
    save("night", loop(smooth(noise(4.0), 60) * 1.5), 0.4)
    # 一段很慢的低音铺底，白天夜里都用，靠音量变化区分。
    time = t(16.0)
    pad = np.zeros_like(time)
    for i, chord in enumerate([(110, 164.8, 220), (98, 146.8, 196), (87.3, 130.8, 174.6), (98, 146.8, 185)]):
        centre = 2.0 + i * 4.0
        distance = np.abs((time - centre + 8) % 16 - 8)
        envelope = np.clip(1.25 - distance / 2.4, 0, 1)
        for f in chord:
            pad += envelope * (np.sin(2 * np.pi * f * time) + 0.4 * np.sin(2 * np.pi * f * 1.004 * time))
    plucks = [(1.0, 440), (3.0, 523.3), (5.5, 392), (7.0, 440), (9.0, 349.2), (11.0, 440), (13.0, 392), (14.5, 370)]
    music = pad * 0.3 + place(16.0, [(a, tone(1.4, f) * decay(1.4, 3.5)) for a, f in plucks]) * 0.9
    save("music", music, 0.4)
    # 巨尸很慢很重的一脚：低音给耳机，手机喇叭放不出低音，靠上面一层三百到一千赫兹的闷响和碎石。
    thud = (tone(0.3, 620, 330) + tone(0.3, 430, 300) * 0.8) * decay(0.3, 15)
    grit = smooth(noise(0.45), 14) - smooth(noise(0.45), 70) * 0.3
    save("stomp", place(0.8, [(0.01, thud * 0.9), (0.05, grit * decay(0.45, 9) * 2.2), (0, tone(0.7, 62, 30) * decay(0.7, 7) * 1.6), (0, smooth(noise(0.3), 30) * decay(0.3, 16) * 2.0), (0.06, smooth(noise(0.4), 6) * decay(0.4, 14) * 0.25)]), 0.85)
    # 首领露出破绽：一声脆响往上挑，和捡东西的声音分得开。
    save("open", place(0.4, [(0, clank(0.12, 1500, 40) * 0.6), (0.03, tone(0.32, 1568) * decay(0.32, 11)), (0.03, tone(0.32, 2349) * decay(0.32, 14) * 0.6)]), 0.6)

    # 隔着面罩喘一口：吸气尖一点，呼气闷一点。没戴面罩就咳两声。
    puff = lambda seconds, soft: (smooth(noise(seconds), soft) - smooth(noise(seconds), soft * 6)) * np.sin(np.pi * t(seconds) / seconds) ** 1.4
    save("breath", place(1.15, [(0, puff(0.42, 5) * 0.7), (0.55, puff(0.58, 13) * 1.6)]), 0.6)
    bark = lambda seconds: (smooth(noise(seconds), 6) * 2.2 + groan(seconds, 150, 210) * 0.5) * decay(seconds, 13)
    save("cough", place(0.85, [(0, bark(0.3)), (0.32, bark(0.4) * 0.8)]), 0.6)
    # 蹚水的一步。
    save("splash", place(0.45, [(0, smooth(noise(0.35), 5) * decay(0.35, 11)), (0.09, smooth(noise(0.3), 12) * decay(0.3, 9) * 1.3)]), 0.5)

    # 主角急闪：鞋底一蹬，风声从耳边扫过去，最后蹭着地刹住。震开用上面的 stomp。
    rush = (smooth(noise(0.34), 4) - smooth(noise(0.34), 24)) * np.sin(np.pi * np.linspace(0, 1, int(RATE * 0.34)) ** 0.6) ** 2
    scrape = (smooth(noise(0.24), 3) - smooth(noise(0.24), 12)) * decay(0.24, 13) * np.minimum(t(0.24) * 60, 1)
    save("dash", place(0.62, [(0, smooth(noise(0.10), 12) * decay(0.10, 38) * 2.0), (0.01, rush * 1.1), (0.27, scrape * 1.2)]), 0.55)
    # 硬撑：憋住一口气，吼出来，底下两下心跳。
    roar = groan(0.62, 105, 185) * np.minimum(t(0.62) * 14, 1)
    beat = lambda: tone(0.16, 78, 44) * decay(0.16, 16)
    save("brace", place(1.25, [(0, puff(0.30, 4) * 0.8), (0.31, roar * 1.5), (0.36, (smooth(noise(0.5), 5) - smooth(noise(0.5), 30)) * decay(0.5, 6) * 0.7), (0.30, beat() * 1.2), (0.78, beat()), (0.98, beat() * 0.7)]), 0.75)

    # 巢穴的心跳：一声沉闷的“嘣”，像隔着厚肉擂一面大鼓。起音是软的，没有脆响；手机喇叭放不出最低的那层，靠压出来的一两百赫兹泛音听见。
    drum = np.tanh((tone(0.60, 92, 46) * decay(0.60, 7.5) + tone(0.60, 176, 104) * decay(0.60, 11) * 0.85) * np.minimum(t(0.60) * 90, 1) * 2.2)
    hide = smooth(smooth(noise(0.30), 60), 60) * decay(0.30, 15) * 3.0
    save("heart", smooth(place(0.95, [(0, drum), (0, hide), (0.11, smooth(drum, 40) * 0.30), (0.21, smooth(drum, 60) * 0.14)]), 14), 0.9)

    # 生物燃油提取器的榨油声，都能首尾相接循环放。一级四秒一轮：石头坠着压杆分五顿往下走，每顿吱嘎一声，到底油咕噜噜淌一阵，再抬起来；五顿的时刻和 extractor.gd 的 _press 对得上。
    def creak(seconds, low, high):
        """干木头咬着铁轴：一粒一粒卡住又滑开，越走越密，再过几个木头的共鸣"""
        n = int(RATE * seconds)
        beat = np.cumsum(np.linspace(low, high, n) * (1 + 0.25 * smooth(noise(seconds)[:n], 400) * 20)) / RATE
        grain = (np.diff(np.floor(beat), prepend=0) > 0) * rng.uniform(0.5, 1, n)
        out = np.zeros(n)
        for f, q, g in [(310, 60, 1.0), (640, 80, 0.8), (1130, 110, 0.55), (1850, 160, 0.3)]:
            out += g * np.convolve(grain, np.sin(2 * np.pi * f * t(0.06)) * np.exp(-t(0.06) * q))[:n]
        return out * np.sin(np.pi * np.linspace(0, 1, n) ** 0.7) ** 0.8

    def glug(seconds, count):
        """油往桶里淌：一串音高往上挑的小气泡"""
        parts = []
        for i in range(count):
            f = rng.uniform(170, 330)
            parts.append((rng.uniform(0, seconds - 0.14), tone(0.12, f, f * 1.7) * np.sin(np.pi * t(0.12) / 0.12) ** 2 * rng.uniform(0.4, 1)))
        return place(seconds, parts)

    def ring(total, parts):
        """放得比一轮长的尾巴绕回开头，循环没有接缝"""
        long = place(total * 2, parts)
        n = int(total * RATE)
        return long[:n] + long[n:2 * n]

    knock = lambda: tone(0.16, 190, 95) * decay(0.16, 26) + smooth(noise(0.16), 10) * decay(0.16, 40)
    strokes = [(i * 0.496, creak(0.30, 46 - i * 4, 82 - i * 5) * 0.8) for i in range(5)] + [(i * 0.496 + 0.22, knock() * 0.45) for i in range(5)]
    save("press1", ring(4.0, strokes + [(1.9, glug(1.3, 11) * 0.5), (2.88, creak(0.95, 60, 30) * 0.5), (3.86, clank(0.3, 240, 16) * 0.5)]), 0.6)
    # 二级三秒一轮：电动机嗡嗡带着皮带轮，螺杆拧下去越压越沉，松开时咔嗒一下。所有嗡声都是整数圈，接得上。
    time = t(3.0)
    load = np.interp(time, [0, 1.65, 1.98, 3.0], [0, 1, 1, 0])
    hum = sum(np.sin(2 * np.pi * 50 * k * time + load * 1.2 * k) / k ** 1.1 for k in (1, 2, 3, 4, 6, 9)) * (0.55 + 0.45 * load)
    belt = [(i / 3 + 0.02, smooth(noise(0.07), 5) * decay(0.07, 50) * 0.5) for i in range(9)]
    save("press2", hum * 0.42 + ring(3.0, belt + [(1.55, creak(0.4, 90, 60) * 0.35), (1.7, glug(1.1, 13) * 0.45), (1.98, clank(0.3, 420, 18) * 0.5)]), 0.5)
    # 三级平顺：低低的电机声、两只活塞一秒两三下地喘气、油在管子里匀匀地流。活塞周期照 extractor.gd 的 8 弧度每秒，三个来回正好一轮。
    cycle = 2 * np.pi / 8
    span = cycle * 3
    time = np.arange(int(RATE * span)) / RATE
    hum = sum(np.sin(2 * np.pi * round(74 * span) / span * k * time) / k ** 1.5 for k in (1, 2, 3, 5))
    puffs = [(i * cycle / 2 + 0.05, (smooth(noise(0.24), 3) - smooth(noise(0.24), 14)) * np.sin(np.pi * t(0.24) / 0.24) ** 2 * (0.6 if i % 2 else 0.8)) for i in range(6)]
    save("press3", hum * 0.4 + ring(span, puffs + [(i * cycle / 2, tone(0.12, 130, 80) * decay(0.12, 30) * 0.5) for i in range(6)] + [(0.2, glug(span - 0.3, 16) * 0.28)])[:len(time)], 0.45)
    # 一具砸进桶里：先是闷的一声，铁皮跟着嗡一下，再咕噜两口。
    save("gulp", place(1.2, [(0, tone(0.3, 130, 55) * decay(0.3, 12) * 1.5), (0, smooth(noise(0.25), 14) * decay(0.25, 18) * 1.6), (0.02, clank(0.8, 118, 6) * 0.5), (0.35, glug(0.8, 9) * 0.6)]), 0.75)


if __name__ == "__main__":
    main()
