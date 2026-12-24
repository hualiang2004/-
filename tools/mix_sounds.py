"""把 CC0 录音剪成夜里用的声音，输出到 assets/sounds。来源和作者见 assets/sounds/SOURCES.md。

先把素材仓库克隆到一个文件夹（SOURCES.md 里写了是哪几个），再运行：
python3 tools/mix_sounds.py 素材文件夹
"""
import pathlib
import subprocess
import sys

import numpy as np

from make_sounds import RATE, loop, place, save, smooth

rng = np.random.default_rng(11)


def read(name):
    """按文件名结尾找一段录音，转成单声道。"""
    found = sorted(path for path in pathlib.Path(sys.argv[1]).rglob("*") if str(path).endswith(name))
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(found[0]), "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16) / 32768


def trim(x, floor=0.02):
    """去掉头尾的静音，两头各留一小段淡入淡出。"""
    loud = np.nonzero(np.abs(x) > floor * np.abs(x).max())[0]
    x = x[loud[0]:loud[-1] + 1].copy()
    edge = min(len(x) // 4, int(RATE * 0.02))
    x[:edge] *= np.linspace(0, 1, edge)
    x[-edge:] *= np.linspace(1, 0, edge)
    return x


def pitch(x, factor):
    """慢放压低，或者快放提高。"""
    return np.interp(np.arange(0, len(x) - 1, factor), np.arange(len(x)), x)


def far(x, blur, tail=1.6):
    """远处传来的：高音听不见，带一点空旷的回声。"""
    x = smooth(np.concatenate([x, np.zeros(int(RATE * tail))]), blur)
    out = x.copy()
    for i in range(24):
        gap = int(RATE * rng.uniform(0.05, tail))
        out[gap:] += x[:-gap] * 0.30 * np.exp(-3.2 * gap / RATE / tail)
    return out


def level(x):
    """几段录音叠在一起前先调到一样响。"""
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * 0.1


def main():
    crickets = read("cricketsounds090613.wav")[int(RATE * 6):int(RATE * 15)]
    save("crickets", loop(crickets - smooth(crickets, 9), 0.6), 0.5)

    moans = [level(trim(read(f"undead-{i}.ogg"))) for i in range(1, 5)]
    crowd = [level(trim(read(f"ZombieMoan{i}.wav"))) for i in range(1, 4)]
    save("howl1", far(place(4.0, [(0, pitch(moans[0], 0.8)), (0.6, pitch(crowd[0], 0.9)), (1.3, pitch(moans[2], 0.85) * 0.7)]), 7), 0.7)
    save("howl2", far(place(4.2, [(0, pitch(crowd[1], 0.75)), (0.9, pitch(moans[1], 0.8)), (1.6, pitch(crowd[2], 0.8) * 0.8)]), 7), 0.7)
    save("dog1", far(trim(read("dog_barking_mono.wav")), 3, 1.0), 0.6)
    save("dog2", far(trim(read("Dog/Dog 1.wav"))[:int(RATE * 4.5)], 3, 1.0), 0.6)

    for i, moan in enumerate(moans):
        save(f"growl{i + 1}", moan, 0.7)
    for i, name in enumerate(["zombie-17.wav", "zombie-18.wav", "zombie-21.wav"]):
        save(f"snarl{i + 1}", trim(read(name)), 0.8)

    boom = np.exp(-np.arange(int(RATE * 0.5)) / RATE * 13) * np.sin(2 * np.pi * np.cumsum(np.linspace(78, 44, int(RATE * 0.5))) / RATE)
    for i, name in enumerate(["metal_sheet_03.ogg", "metal_sheet_05.ogg", "metal_sheet_06.ogg"]):
        hit = trim(read(name))
        save(f"bang{i + 1}", place(0.8, [(0, hit / np.abs(hit).max()), (0, boom * 0.8)]), 0.95)

    steps = [level(trim(read(f"Fantozzi-Sand{i}.flac"))) for i in ("L1", "R1", "L2", "R2")]
    for i in range(3):
        # 一群人拖着脚跑过来，步子不整齐。
        parts = [(0.23 * j + rng.uniform(0, 0.12), pitch(steps[rng.integers(4)], rng.uniform(0.75, 1.0)) * rng.uniform(0.5, 1.0)) for j in range(6)]
        save(f"feet{i + 1}", place(1.8, parts), 0.6)


if __name__ == "__main__":
    main()
