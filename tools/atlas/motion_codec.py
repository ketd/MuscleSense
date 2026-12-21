"""MSZ1: lossless XOR prediction between corresponding MSA1 pose records."""

import io
import struct
import zlib
from pathlib import Path
import numpy as np

HEADER = struct.Struct("<4s3I8f")
MAX_BYTES = 80 * 1024 * 1024


def poses(data):
    tag, n, i, k, *_ = HEADER.unpack_from(data)
    offset = HEADER.size + 4 * (i + n)
    if (
        tag != b"MSA1"
        or not 1 <= n <= 250000
        or not 3 <= i <= 1500000
        or i % 3
        or not 1 <= k <= 32
        or offset + 8 * n * k != len(data)
        or len(data) > MAX_BYTES
    ):
        raise ValueError("Invalid MSA1 header")
    return np.frombuffer(data, dtype="<u4", offset=offset).reshape(k, 2 * n)


def compress(raw):
    data = bytearray(raw)
    frames = poses(data)
    for i in range(len(frames) - 1, 0, -1):
        frames[i] ^= frames[i - 1]
    stream = zlib.compressobj(4, wbits=-15)
    return struct.pack("<4sI", b"MSZ1", len(data)) + stream.compress(data) + stream.flush()


def decompress(block):
    if block[:4] == b"MSA1":
        poses(block)
        return block
    magic, size = struct.unpack_from("<4sI", block)
    if magic != b"MSZ1" or not HEADER.size < size <= MAX_BYTES:
        raise ValueError("Invalid MSZ1 header")
    dec = zlib.decompressobj(wbits=-15)
    buf = bytearray(dec.decompress(block[8:], size + 1))
    if len(buf) != size or not dec.eof or dec.unused_data:
        raise ValueError("Damaged MSZ1 stream")
    frames = poses(buf)
    for i in range(1, len(frames)):
        frames[i] ^= frames[i - 1]
    return bytes(buf)


def read_motion(path):
    return io.BytesIO(decompress(Path(path).read_bytes()))


def encode_file(path):
    path = Path(path)
    raw = path.read_bytes()
    if raw[:4] == b"MSZ1":
        decompress(raw)
        return
    data = compress(raw)
    if decompress(data) != raw:
        raise ValueError("MSZ1 round trip mismatch")
    path.write_bytes(data)


if __name__ == "__main__":
    import sys

    for f in sorted(Path(sys.argv[1]).glob("*.msa")):
        encode_file(f)
        print(f.name, f.stat().st_size, flush=True)
