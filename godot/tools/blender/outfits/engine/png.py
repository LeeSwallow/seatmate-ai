"""PNG 쓰기와 읽기(8비트). Blender의 색 변환을 거치지 않는다."""
import struct
import zlib

import numpy as np


def write(path, A):
    """A: (높이, 너비, 채널) 0~1 또는 uint8. 첫 줄이 그림의 맨 위"""
    A = np.asarray(A)
    if A.dtype != np.uint8:
        A = (np.clip(A, 0, 1) * 255 + 0.5).astype(np.uint8)
    if A.ndim == 2:
        A = A[..., None]
    h, w, c = A.shape
    kind = {1: 0, 3: 2, 4: 6}[c]
    raw = np.zeros((h, 1 + w * c), np.uint8)
    raw[:, 1:] = A.reshape(h, -1)
    # 윗줄과의 차이만 적으면 훨씬 작아진다
    raw[1:, 0] = 2
    raw[1:, 1:] = A.reshape(h, -1)[1:] - A.reshape(h, -1)[:-1]

    def chunk(t, d):
        return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    with open(path, 'wb') as f:
        f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, kind, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw.tobytes(), 6)) + chunk(b'IEND', b''))
