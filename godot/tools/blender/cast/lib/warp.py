"""얼굴과 몸의 생김새를 바꾼다. 공간 전체를 매끄럽게 휘게 하는 함수라서
기본 모양과 표정(셰이프 키)에 똑같이 걸면 눈꺼풀과 입이 서로 어긋나지 않는다."""
import numpy as np
from .mesh import smooth

EYE = np.array([0.034, -0.055, 1.4435])


def face(p, eye_h=1.0, eye_w=1.0, eye_tilt=0.0, eye_out=0.0, eye_up=0.0, long=0.0, jaw=0.0, chin=0.0,
         cheek=0.0, nose=0.0, nose_up=0.0, mouth_w=1.0, mouth_up=0.0, brow_up=0.0, brow_tilt=0.0):
    p = np.array(p, float)
    front = 1 - smooth(-0.045, 0.012, p[:, 1])
    for s in (1, -1):
        c = EYE * np.array([s, 1, 1])
        d = p - c
        # 눈 주변에서 1, 눈썹과 볼 쪽으로 갈수록 0
        r = np.sqrt((d[:, 0] / 0.040) ** 2 + (d[:, 2] / 0.034) ** 2)
        w = (1 - smooth(0.62, 1.12, r)) * front
        x, z = d[:, 0], d[:, 2]
        # 눈꺼풀이 눈동자를 지나 감기므로 세로 배율은 아래 눈꺼풀을 기준으로 잡는다
        base = -0.012
        nz = base + (z - base) * eye_h
        nx = x * eye_w
        a = np.radians(eye_tilt) * s
        rx, rz = nx * np.cos(a) - nz * np.sin(a), nx * np.sin(a) + nz * np.cos(a)
        p[:, 0] += w * (rx - x + s * eye_out)
        p[:, 2] += w * (rz - z + eye_up)
        # 눈썹
        b = (1 - smooth(0.55, 1.15, np.sqrt(((p[:, 0] - s * 0.036) / 0.042) ** 2 + ((p[:, 2] - 1.4835) / 0.011) ** 2))) * front
        p[:, 2] += b * (brow_up + np.sin(np.radians(brow_tilt)) * (p[:, 0] * s - 0.036))
    # 아래 얼굴. 턱끝은 z=1.352, 입은 1.386, 코끝은 1.407이다. 목은 따로 된 메시라 건드리지 않는다
    neck = 1 - smooth(-0.045, 0.0, p[:, 1])
    side = 1 - smooth(0.0, 0.05, p[:, 1])
    p[:, 0] *= 1 - jaw * (1 - smooth(1.356, 1.432, p[:, 2])) * side
    p[:, 2] -= long * (1 - smooth(1.366, 1.426, p[:, 2])) * neck
    ch = np.exp(-(((np.abs(p[:, 0]) - 0.055) / 0.018) ** 2 + ((p[:, 2] - 1.412) / 0.02) ** 2)) * front
    p[:, 0] *= 1 + cheek * ch
    n = np.exp(-((p[:, 0] / 0.010) ** 2 + ((p[:, 2] - 1.408) / 0.012) ** 2)) * (p[:, 1] < -0.06)
    p[:, 1] -= nose * n
    p[:, 2] += nose_up * n
    c = np.exp(-(((p[:, 0]) / 0.018) ** 2 + ((p[:, 2] - (1.355 - long)) / 0.012) ** 2)) * neck
    p[:, 1] -= chin * c
    # 입. 이와 혀도 함께 움직여야 하므로 앞뒤 구분 없이 건다
    m = np.exp(-((p[:, 0] / 0.030) ** 2 + ((p[:, 2] - (1.386 - long * 0.7)) / 0.014) ** 2)) * (p[:, 1] < -0.02)
    p[:, 0] *= 1 + (mouth_w - 1) * m
    p[:, 2] += mouth_up * m
    return p


def body(p, leg=1.0, torso=1.0, arm=1.0, shoulder=1.0, bust=1.0, waist=1.0, hip=1.0, head=1.0):
    """키와 비율. 다리와 몸통은 세로로, 팔은 가로로 늘인다. 뼈에도 똑같이 건다."""
    p = np.array(p, float)
    x, y, z = p[:, 0].copy(), p[:, 1].copy(), p[:, 2].copy()
    A, N = 0.868, 1.313
    nz = np.where(z < A, z * leg, np.where(z < N, A * leg + (z - A) * torso, A * leg + (N - A) * torso + (z - N)))
    # 가슴: 윗옷을 껴입은 몸매로 다듬는다
    if bust != 1:
        b = np.exp(-(((np.abs(x) - 0.055) / 0.05) ** 2 + ((z - 1.175) / 0.055) ** 2)) * (y < -0.035)
        y = y + b * (bust - 1) * (y + 0.035)
    if waist != 1:
        k = 1 + (waist - 1) * np.exp(-((z - 1.02) / 0.06) ** 2) * (np.abs(x) < 0.2)
        x, y = x * k, y * k
    if hip != 1:
        k = 1 + (hip - 1) * np.exp(-((z - 0.86) / 0.09) ** 2) * (np.abs(x) < 0.2)
        x, y = x * k, y * k
    S = 0.075
    sx = np.sign(x)
    ax = np.abs(x)
    up = smooth(1.13, 1.22, z)
    nx = np.where(ax < S, ax * shoulder, S * shoulder + (ax - S) * arm)
    x = np.where((ax > 0.17) | (up > 0), sx * (ax * (1 - np.where(ax > 0.17, 1, up)) + nx * np.where(ax > 0.17, 1, up)), x)
    if head != 1:
        H = A * leg + (N - A) * torso + 0.065
        k = smooth(H - 0.02, H + 0.01, nz)
        s = 1 + (head - 1) * k
        x, y, nz = x * s, 0.02 + (y - 0.02) * s, H + (nz - H) * s
    return np.stack([x, y, nz], 1)
