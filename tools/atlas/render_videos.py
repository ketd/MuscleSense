"""Generate the app's paired offline movement demonstrations."""

import argparse
import math
import os
from pathlib import Path
from subprocess import PIPE, Popen, run
from tempfile import TemporaryDirectory

import numpy as np
from actions import CONTENT, Action
from fitdata import ROOT
from plank import Plank
from scipy.ndimage import gaussian_filter1d
from strength import Strength

MOVES = ("push-up", "squat", "biceps-curl", "plank", "bent-over-row", "lateral-raise")
FRAMES = 96


def camera(move, k, detail, height):
    """Return yaw, elevation, vertical span and focal point."""
    u = (1 - math.cos(math.pi * k / 95)) * 0.5
    p = (1 - math.cos(2 * math.pi * k / 95)) * 0.5
    if move == "squat":
        if detail:
            return 105 + 25 * u, 6, 1.229, 0, 0.56, 0.154
        return 39 + 20 * u, 6.3, height / 0.886, 0, height * 0.496, 0.168 + 0.044 * p
    if move == "biceps-curl":
        if detail:
            return 72 - 16 * u, 4, 0.862, 0.068, 1.112 + 0.045 * p, 0.138
        return 30 + 16 * u, 5.6, 1.17, 0, 1.196, 0.062
    if move == "push-up":
        if detail:
            return 34 - 10 * u, 5, 1.052, 0.02, 0.315, 1.142
        return 60 - 14 * u, 10 + 4 * u, 1.83 - 0.20 * u, 0, 0.32, 0.807
    if move == "plank":
        if detail:
            return 92 - 26 * u, -48 - 22 * u, 0.595 - 0.052 * u, 0, 0.214, 1.035
        return 51 + 36 * u, 16 - 13 * u, 1.805 + 0.56 * u - 0.265 * u * u, 0, 0.216, 0.884 - 0.022 * u
    if move == "lateral-raise":
        if detail:
            return (
                123 - 8 * u,
                22.0,
                1.15,
                0.073,
                1.176 + 0.019 * (1 - math.cos(math.pi * k / 48)) * 0.5,
                0.081,
            )
        return 12 + 13 * u, 5.8, 1.91, 0, 0.856, 0.035
    if move == "bent-over-row":
        if detail:
            return 145 - 10 * u, 22.0, 1.215, 0.027, 0.961, 0.141
        return 126 - 14 * u, 12, 1.580, 0, 0.693, 0.127
    raise ValueError(move)


def scene(move, sex):
    if move == "plank":
        return Plank(sex)
    if move in ("bent-over-row", "lateral-raise"):
        return Strength(sex, move)
    return Action(sex, move, FRAMES)


def prepare(folder, move, keys):
    for sex in ("male", "female"):
        scene(move, sex).output(folder / "mesh" / f"{move}-{sex}", [0] if move == "plank" else keys)
    heights = np.zeros(len(keys))
    if move == "squat":
        poses = folder / "mesh" / "squat-male"
        for i, k in enumerate(keys):
            heights[i] = np.fromfile(poses / f"{k:03d}.bin", np.float32).reshape(-1, 3)[:, 1].max()
        if len(keys) == FRAMES:
            heights = gaussian_filter1d(heights, 3.75, mode="wrap")
    with (folder / "cameras").open("w") as fp:
        scale = (
            0.963 if move == "plank" else 0.971 if move in ("lateral-raise", "bent-over-row") else 0.974
        )
        for detail in (False, True):
            for k, h in zip(keys, heights):
                male = camera(move, k, detail, h)
                yaw, pitch, span, x, y, z = male
                female = (yaw, pitch, span * scale, x * 0.963, y * 0.963, z * 0.963)
                print(0 if move == "plank" else k, *male, *female, file=fp)


def encode(renderer, tmp, move, output, jobs):
    # Render synchronized male and female views side by side, then split.
    ffmpeg = ["ffmpeg", "-nostdin", "-loglevel", "error", "-y"]
    source = [
        "-f",
        "rawvideo",
        "-pix_fmt",
        "rgb24",
        "-s",
        "1920x960",
        "-framerate",
        "30",
        "-i",
        "pipe:0",
    ]
    h264 = [
        "-c:v",
        "libx264",
        "-preset",
        "veryfast",
        "-colorspace",
        "bt709",
        "-color_primaries",
        "bt709",
        "-color_trc",
        "bt709",
    ]
    metadata = [
        "-metadata",
        "copyright=MuscleSense | CC BY-SA 4.0 | https://creativecommons.org/licenses/by-sa/4.0/",
        "-metadata",
        "comment=" + (CONTENT / "CREDITS.txt").read_text(),
    ]
    files = []
    for sex in ("male", "female"):
        files += ["-map", f"[{sex}]", "-an", *h264]
        files += ["-threads", "2", "-movflags", "faststart", "-crf", "15"]
        files += [*metadata, str(tmp / f"{move}-{sex}.mp4")]
    split = "[0:v]split=2[l][r];[l]crop=960:960:0:0,format=yuv420p[male];[r]crop=960:960:960:0,format=yuv420p[female]"
    master = tmp / "pair.mp4"
    if move == "plank":
        # The plank is a held pose. Reuse its geometry while moving the camera.
        split = split.replace("[0:v]split", "[0:v]scale=out_color_matrix=bt709,format=yuv420p,split")
        first = ["-filter_complex", split, *files]
    else:
        first = h264 + [
            "-threads",
            "4",
            "-crf",
            "10",
            "-pix_fmt",
            "yuv444p",
            "-vf",
            "scale=out_color_matrix=bt709",
        ]
        first.append(str(master))
    with (
        (tmp / "cameras").open() as fp,
        Popen([renderer, move, "960", "960", str(jobs)], cwd=tmp, stdin=fp, stdout=PIPE) as render,
    ):
        try:
            run([*ffmpeg, *source, *first], stdin=render.stdout, check=True)
        finally:
            render.stdout.close()
        if render.wait() != 0:
            raise RuntimeError(f"Renderer failed for {move}")
    if move != "plank":
        run([*ffmpeg, "-i", str(master), "-filter_complex", split, *files], check=True)
    for video in tmp.glob(move + "-*.mp4"):
        video.replace(output / video.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True, help="Destination for MP4 files")
    parser.add_argument(
        "--exercise", choices=MOVES, action="append", help="Repeat to select several exercises"
    )
    parser.add_argument(
        "--jobs", type=int, choices=range(1, 9), default=3, help="Frames to render concurrently"
    )
    parser.add_argument(
        "--smoke", action="store_true", help="Write only two frames per camera in a smoke subfolder"
    )
    args = parser.parse_args()
    out = args.output.resolve()
    keys = range(FRAMES)
    if args.smoke:
        out = out / "smoke"
        keys = [0, 48]
    out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out) as build:
        renderer = Path(build) / "render"
        run(
            [
                os.getenv("CXX", "c++"),
                "-std=c++17",
                "-O3",
                "-pthread",
                ROOT / "render.cpp",
                "-o",
                renderer,
            ],
            check=True,
        )
        for move in args.exercise or MOVES:
            print(move, flush=True)
            with TemporaryDirectory(dir=build) as directory:
                temp = Path(directory)
                prepare(temp, move, keys)
                encode(renderer, temp, move, out, args.jobs)
    print(out)


if __name__ == "__main__":
    main()
