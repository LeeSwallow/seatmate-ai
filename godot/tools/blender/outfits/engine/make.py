"""옷마다 되풀이되는 짓기: 부딪힐 몸, 재단 크기, 옷본에서 천까지."""
import numpy as np

from .body import inflate
from .paint import smooth
from .sim import drape


def bulk(b, *layers):
    """안에 무엇을 입었는지에 맞춰 부풀린 몸. layers: (아래 높이, 위 높이, 두께)"""
    z = b.closed_v[:, 2]
    x = np.abs(b.closed_v[:, 0])
    g = np.zeros(len(z))
    for lo, hi, t in layers:
        g = np.maximum(g, t * smooth(lo - 0.02, lo + 0.01, z) * smooth(hi + 0.02, hi - 0.01, z) * (x < 0.53))
    return inflate(b.closed_v, b.closed_f, g), b.closed_f


def settle(low, colliders, fabric, rest=None, shrink=None, hold=None, high=None, **k):
    """low(게임에 쓰는 면)를 한 번 더 나눠 천 계산을 하고, 결과를 low와 high로 돌려준다"""
    q = high or low.split()
    r = drape(q, colliders, fabric, rest=rest, shrink=shrink, hold=None if hold is None else np.clip(hold, 0, 1), **k)
    low = low.copy()
    low.P = r.P[:len(low.P)]
    return low, r


def across(u):
    """소매는 팔을 따라, 몸통은 위아래로 올을 세운다"""
    return None
