#!/usr/bin/env python3
"""
Aether Crypt — Original Procedural Retro Audio & Music Generator
Synthesizes crisp 16-bit PCM WAV sound effects and looping multi-track BGM
using NumPy (100% original, zero external copyrighted assets).
"""

import wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
AUDIO = ROOT / "assets" / "audio"
SR = 22050


def write_wav(rel_path: str, samples: np.ndarray):
    full = AUDIO / rel_path
    full.parent.mkdir(parents=True, exist_ok=True)
    peak = np.max(np.abs(samples)) if len(samples) else 1.0
    if peak > 0.95:
        samples = samples / peak * 0.92
    pcm = np.clip(samples * 32767.0, -32768, 32767).astype(np.int16)
    with wave.open(str(full), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def env_decay(n: int, power: float = 2.0) -> np.ndarray:
    t = np.linspace(0.0, 1.0, n, endpoint=False)
    attack = np.minimum(1.0, t * 40.0)
    return attack * ((1.0 - t) ** power)


def tone_sweep(dur: float, f0: float, f1: float, wave_type: str = "square", decay: float = 2.0, noise_mix: float = 0.0) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False)
    freqs = np.linspace(f0, f1, n)
    phase = 2.0 * np.pi * np.cumsum(freqs) / SR
    if wave_type == "square":
        sig = np.sign(np.sin(phase)) * 0.6
    elif wave_type == "saw":
        sig = (2.0 * ((phase / (2.0 * np.pi)) % 1.0) - 1.0) * 0.6
    elif wave_type == "tri":
        sig = (2.0 / np.pi) * np.arcsin(np.sin(phase)) * 0.8
    else:
        sig = np.sin(phase) * 0.8
    if noise_mix > 0.0:
        rng = np.random.default_rng(int(f0 * 10 + f1))
        sig = sig * (1.0 - noise_mix) + rng.uniform(-1.0, 1.0, n) * noise_mix
    return sig * env_decay(n, decay)


def chord_chime(freqs: list[float], step: float = 0.06, tail: float = 0.16, wave_type: str = "tri") -> np.ndarray:
    total = int(SR * (step * len(freqs) + tail))
    buf = np.zeros(total, dtype=np.float64)
    for idx, f in enumerate(freqs):
        start = int(idx * step * SR)
        seg = tone_sweep(tail + 0.04, f, f * 1.01, wave_type, 1.8)
        end = min(total, start + len(seg))
        buf[start:end] += seg[: end - start] * 0.55
    return buf


def generate_sfx():
    sfx = {
        "sfx/pistol.wav": tone_sweep(0.11, 520, 140, "square", 2.5, 0.35),
        "sfx/revolver.wav": tone_sweep(0.18, 380, 75, "saw", 2.2, 0.45),
        "sfx/rifle.wav": tone_sweep(0.09, 640, 190, "square", 2.8, 0.40),
        "sfx/minigun.wav": tone_sweep(0.06, 720, 260, "square", 3.0, 0.45),
        "sfx/shotgun.wav": tone_sweep(0.24, 240, 48, "saw", 1.8, 0.65),
        "sfx/sniper.wav": tone_sweep(0.26, 980, 110, "saw", 2.0, 0.30),
        "sfx/railgun.wav": tone_sweep(0.32, 1400, 180, "saw", 1.6, 0.15) + tone_sweep(0.32, 420, 90, "sine", 1.5),
        "sfx/laser.wav": tone_sweep(0.18, 1200, 720, "sine", 1.4, 0.05) * 0.7 + tone_sweep(0.18, 600, 360, "square", 1.6) * 0.3,
        "sfx/magic.wav": chord_chime([523.25, 659.25, 783.99], 0.025, 0.14, "sine"),
        "sfx/explosive_launch.wav": tone_sweep(0.20, 220, 80, "tri", 1.8, 0.35),
        "sfx/explosion.wav": tone_sweep(0.45, 130, 28, "saw", 1.4, 0.78),
        "sfx/melee.wav": tone_sweep(0.12, 850, 220, "tri", 2.2, 0.50),
        "sfx/deflect.wav": chord_chime([980.0, 1480.0], 0.02, 0.12, "square"),
        "sfx/reload.wav": chord_chime([320.0, 460.0], 0.07, 0.08, "square"),
        "sfx/empty.wav": tone_sweep(0.05, 190, 140, "square", 3.5),
        "sfx/hit_enemy.wav": tone_sweep(0.07, 300, 110, "square", 2.8, 0.25),
        "sfx/crit.wav": chord_chime([880.0, 1320.0], 0.025, 0.12, "tri"),
        "sfx/armor_hit.wav": tone_sweep(0.11, 540, 260, "tri", 2.2, 0.20),
        "sfx/armor_break.wav": tone_sweep(0.26, 620, 120, "saw", 1.5, 0.45),
        "sfx/player_hurt.wav": tone_sweep(0.20, 210, 70, "saw", 1.8, 0.30),
        "sfx/armor_regen.wav": chord_chime([440.0, 660.0], 0.04, 0.10, "sine"),
        "sfx/enemy_death.wav": tone_sweep(0.22, 340, 65, "saw", 1.8, 0.40),
        "sfx/coin.wav": chord_chime([987.77, 1318.51], 0.045, 0.12, "square"),
        "sfx/energy_orb.wav": chord_chime([659.25, 987.77], 0.035, 0.10, "sine"),
        "sfx/chest_open.wav": chord_chime([523.25, 659.25, 783.99, 1046.5], 0.06, 0.18, "tri"),
        "sfx/door_lock.wav": tone_sweep(0.18, 160, 75, "square", 2.0, 0.30),
        "sfx/room_clear.wav": chord_chime([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.065, 0.24, "tri"),
        "sfx/skill_cast.wav": tone_sweep(0.24, 340, 960, "sine", 1.6, 0.12),
        "sfx/freeze.wav": chord_chime([1174.66, 987.77, 1567.98], 0.03, 0.18, "sine"),
        "sfx/heal.wav": chord_chime([440.0, 554.37, 659.25, 880.0], 0.055, 0.22, "sine"),
        "sfx/boss_roar.wav": tone_sweep(0.55, 180, 52, "saw", 1.2, 0.35),
        "sfx/revive.wav": chord_chime([392.0, 523.25, 659.25, 783.99], 0.07, 0.25, "sine"),
        "sfx/ui_click.wav": tone_sweep(0.05, 760, 520, "tri", 3.0),
        "sfx/ui_hover.wav": tone_sweep(0.035, 580, 680, "sine", 3.0) * 0.5,
        "sfx/portal.wav": tone_sweep(0.42, 260, 880, "sine", 1.3, 0.10),
    }
    for path, data in sfx.items():
        write_wav(path, data)
    print(f"Generated {len(sfx)} SFX files.")


def synth_loop(bpm: int, bass_notes: list[int], lead_notes: list[int], arp_notes: list[int], style: str) -> np.ndarray:
    step_dur = 60.0 / bpm / 2.0  # eighth notes
    n_steps = len(lead_notes)
    total = int(SR * step_dur * n_steps)
    buf = np.zeros(total, dtype=np.float64)

    def midi_hz(m: int) -> float:
        return 440.0 * (2.0 ** ((m - 69) / 12.0))

    for i in range(n_steps):
        st = int(i * step_dur * SR)
        seg_n = min(int(step_dur * SR), total - st)
        t = np.linspace(0.0, seg_n / SR, seg_n, endpoint=False)

        # Bass
        bm = bass_notes[i % len(bass_notes)]
        if bm > 0:
            bf = midi_hz(bm)
            bass = (2.0 / np.pi) * np.arcsin(np.sin(2.0 * np.pi * bf * t)) * env_decay(seg_n, 1.2)
            buf[st:st + seg_n] += bass * 0.30

        # Lead
        lm = lead_notes[i]
        if lm > 0:
            lf = midi_hz(lm)
            if style == "boss":
                lead = (2.0 * ((lf * t) % 1.0) - 1.0) * env_decay(seg_n, 1.4)
            elif style == "lobby":
                lead = np.sin(2.0 * np.pi * lf * t) * env_decay(seg_n, 1.1)
            else:
                lead = np.sign(np.sin(2.0 * np.pi * lf * t)) * 0.55 * env_decay(seg_n, 1.5)
            buf[st:st + seg_n] += lead * 0.22

        # Arp
        am = arp_notes[i % len(arp_notes)]
        if am > 0:
            af = midi_hz(am)
            arp = np.sin(2.0 * np.pi * af * t) * env_decay(seg_n, 2.2)
            buf[st:st + seg_n] += arp * 0.14

        # Simple kick/hat percussion
        if style != "lobby":
            if i % 4 == 0:
                k = tone_sweep(min(0.09, step_dur), 125, 38, "sine", 2.2)
                buf[st:st + len(k)] += k * 0.32
            elif i % 4 == 2:
                h = tone_sweep(min(0.05, step_dur), 1600, 900, "sine", 3.5, 0.85)
                buf[st:st + len(h)] += h * 0.12

    return buf


def generate_music():
    tracks = {
        "music/lobby.wav": synth_loop(
            104,
            [45, 0, 45, 0, 48, 0, 48, 0, 43, 0, 43, 0, 41, 0, 43, 0] * 2,
            [69, 0, 72, 76, 74, 0, 72, 0, 67, 0, 71, 74, 72, 0, 69, 0,
             76, 0, 79, 76, 74, 0, 72, 74, 71, 0, 69, 67, 69, 0, 0, 0],
            [57, 60, 64, 60, 60, 64, 67, 64],
            "lobby",
        ),
        "music/forest.wav": synth_loop(
            124,
            [40, 0, 40, 43, 45, 0, 45, 47, 48, 0, 47, 45, 43, 0, 40, 0] * 2,
            [64, 67, 71, 74, 76, 0, 74, 71, 69, 72, 76, 79, 76, 74, 71, 0,
             79, 76, 74, 71, 72, 74, 76, 0, 71, 69, 67, 64, 67, 0, 0, 0],
            [52, 55, 59, 64, 57, 60, 64, 69],
            "dungeon",
        ),
        "music/crypt.wav": synth_loop(
            132,
            [45, 45, 0, 45, 48, 48, 0, 48, 46, 46, 0, 46, 44, 44, 43, 44] * 2,
            [69, 0, 72, 74, 75, 74, 72, 69, 70, 0, 74, 75, 74, 72, 70, 68,
             69, 72, 76, 0, 75, 74, 72, 70, 68, 71, 74, 71, 69, 0, 0, 0],
            [57, 60, 64, 69, 60, 64, 69, 72],
            "dungeon",
        ),
        "music/bay.wav": synth_loop(
            138,
            [43, 0, 43, 46, 48, 0, 48, 46, 41, 0, 41, 43, 46, 46, 43, 41] * 2,
            [67, 70, 74, 0, 72, 70, 67, 70, 74, 77, 74, 72, 70, 0, 67, 0,
             79, 77, 74, 72, 74, 70, 72, 67, 65, 67, 70, 72, 67, 0, 0, 0],
            [55, 58, 62, 67, 60, 63, 67, 70],
            "dungeon",
        ),
        "music/citadel.wav": synth_loop(
            144,
            [40, 40, 52, 40, 43, 43, 55, 43, 45, 45, 57, 45, 47, 47, 45, 43] * 2,
            [76, 0, 79, 76, 74, 76, 71, 0, 72, 76, 79, 81, 79, 76, 74, 0,
             83, 81, 79, 76, 79, 76, 74, 71, 72, 74, 76, 71, 76, 0, 0, 0],
            [64, 67, 71, 76, 67, 71, 74, 79],
            "dungeon",
        ),
        "music/abyss.wav": synth_loop(
            152,
            [36, 36, 48, 36, 39, 39, 51, 39, 41, 41, 53, 41, 38, 38, 37, 36] * 2,
            [72, 75, 78, 75, 80, 0, 78, 75, 73, 75, 78, 73, 72, 0, 70, 0,
             84, 82, 80, 78, 75, 78, 80, 82, 78, 75, 73, 72, 72, 0, 0, 0],
            [60, 63, 66, 72, 63, 66, 70, 75],
            "boss",
        ),
        "music/boss.wav": synth_loop(
            158,
            [38, 38, 50, 38, 41, 41, 53, 41, 43, 43, 55, 43, 40, 40, 41, 43] * 2,
            [74, 74, 77, 74, 81, 0, 79, 77, 76, 77, 79, 76, 74, 73, 74, 0,
             86, 84, 81, 79, 77, 79, 81, 84, 81, 79, 77, 76, 74, 0, 0, 0],
            [62, 65, 69, 74, 65, 69, 72, 77],
            "boss",
        ),
    }
    for path, data in tracks.items():
        write_wav(path, data)
    print(f"Generated {len(tracks)} BGM tracks.")


if __name__ == "__main__":
    generate_sfx()
    generate_music()
