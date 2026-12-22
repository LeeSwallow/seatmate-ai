"""자세. 본 앱과 같은 좌표(왼쪽 +x, 위 +y, 앞 +z)와 같은 회전 값을 쓴다."""
import math

import numpy as np

SEAT = 0.605 - 0.896144  # 앉으면 몸이 이만큼 내려간다


def to_app(P):
    P = np.asarray(P, float)
    return np.stack([-P[..., 0], P[..., 2], P[..., 1]], -1)


def to_blender(P):
    P = np.asarray(P, float)
    return np.stack([-P[..., 0], P[..., 2], P[..., 1]], -1)


def rot(axis, angle):
    a = np.asarray(axis, float)
    a = a / np.linalg.norm(a)
    c, s = math.cos(angle), math.sin(angle)
    x, y, z = a
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * K + (1 - c) * K @ K


def xyz(x=0.0, y=0.0, z=0.0):
    return rot((1, 0, 0), x) @ rot((0, 1, 0), y) @ rot((0, 0, 1), z)


def between(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    v, c = np.cross(a, b), float(a @ b)
    n = np.linalg.norm(v)
    return np.eye(3) if n < 1e-8 else rot(v, math.atan2(n, c))


class Rig:
    def __init__(self, body):
        self.names = body.bones
        self.rest = {b: to_app(p) for b, p in body.joint.items()}
        self.parent = body.parent
        self.local = {b: np.eye(3) for b in self.names}
        self.lift = np.zeros(3)

    def reset(self):
        self.local = {b: np.eye(3) for b in self.names}
        self.lift = np.zeros(3)

    def solve(self):
        self.turn, self.spot = {}, {}
        for b in self.names:
            p = self.parent[b]
            if p is None:
                self.turn[b], self.spot[b] = self.local[b], self.rest[b] + self.lift
            else:
                self.turn[b] = self.turn[p] @ self.local[b]
                self.spot[b] = self.spot[p] + self.turn[p] @ (self.rest[b] - self.rest[p])

    def spin(self, b, world):
        up = self.turn[self.parent[b]]
        self.local[b] = up.T @ world @ up @ self.local[b]
        self.solve()

    def reach(self, side, wrist, point, palm, pole):
        """손목을 목표에 놓는다. game/scripts/character/arm_rig.gd와 같은 셈이다"""
        U, L, H = side + 'UpperArm', side + 'LowerArm', side + 'Hand'
        wrist, pole = np.asarray(wrist, float), np.asarray(pole, float)
        self.solve()
        s, e, w = self.spot[U], self.spot[L], self.spot[H]
        a, b = np.linalg.norm(s - e), np.linalg.norm(e - w)
        c = np.clip(np.linalg.norm(s - wrist), abs(a - b) + 0.01, (a + b) * 0.995)
        ts, tw = (s - e) / a, (w - e) / b
        now = math.acos(np.clip(ts @ tw, -1, 1))
        want = math.acos(np.clip((a * a + b * b - c * c) / (2 * a * b), -1, 1))
        hinge = np.cross(ts, tw)
        hinge = np.array([0, 1.0, 0]) if hinge @ hinge < 1e-6 else hinge
        self.spin(L, rot(hinge, want - now))
        self.spin(U, between(self.spot[H] - s, wrist - s))
        axis = self.spot[H] - s
        axis = axis / np.linalg.norm(axis)
        n = self.spot[L] - s
        n, p = n - axis * (n @ axis), pole - axis * (pole @ axis)
        n, p = n / np.linalg.norm(n), p / np.linalg.norm(p)
        self.spin(U, rot(axis, math.atan2(axis @ np.cross(n, p), n @ p)))
        flat = facing((-1 if side == 'Right' else 1, 0, 0), (0, -1, 0))
        self.local[H] = self.turn[L].T @ (facing(point, palm) @ flat.T)
        over = twist(self.local[U])
        over = power(over, 1 - 0.35)
        self.local[U] = self.local[U] @ over.T
        self.local[L] = over @ self.local[L]
        share = power(twist(self.local[H]), 0.5)
        self.local[L] = self.local[L] @ share
        self.local[H] = share.T @ self.local[H]
        self.solve()

    def matrices(self):
        """뼈마다 (회전, 옮김). 점 p는 R p + t로 간다"""
        self.solve()
        return {b: (self.turn[b], self.spot[b] - self.turn[b] @ self.rest[b]) for b in self.names}

    def dump(self):
        out = {}
        for b in self.names:
            q = quat(self.local[b])
            if abs(q[3]) < 0.99999:
                out[b] = [round(float(v), 5) for v in q]
        return {'lift': [round(float(v), 4) for v in self.lift], 'turn': out}


def facing(point, palm):
    x = np.asarray(point, float)
    x = x / np.linalg.norm(x)
    z = np.cross(x, np.asarray(palm, float))
    z = z / np.linalg.norm(z)
    return np.stack([x, np.cross(z, x), z], 1)


def quat(R):
    w = math.sqrt(max(0, 1 + R[0, 0] + R[1, 1] + R[2, 2])) / 2
    if w > 1e-4:
        return np.array([(R[2, 1] - R[1, 2]) / (4 * w), (R[0, 2] - R[2, 0]) / (4 * w), (R[1, 0] - R[0, 1]) / (4 * w), w])
    v, V = np.linalg.eigh(R)
    a = V[:, -1]
    return np.array([*a, 0.0])


def unquat(q):
    x, y, z, w = np.asarray(q, float) / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def twist(R):
    q = quat(R)
    s = -1.0 if q[3] < 0 else 1.0
    t = np.array([q[0] * s, 0, 0, q[3] * s])
    return np.eye(3) if t @ t < 1e-8 else unquat(t)


def power(R, k):
    q = quat(R)
    if q[3] < 0:
        q = -q
    a = 2 * math.acos(min(1, q[3]))
    return np.eye(3) if a < 1e-6 else rot(q[:3], a * k)


def flip(v):
    return (-v[0], v[1], v[2])


def set_pose(rig, name):
    """시험에 쓰는 자세들. 숫자는 본 앱의 data/poses.json에서 옮겼다"""
    rig.reset()
    L = rig.local
    seated = name in ('typing', 'desk', 'asleep', 'stretch')

    def both(wrist, point, palm, pole, only=None):
        for side in ('Right', 'Left'):
            f = (lambda v: v) if side == 'Right' else flip
            w = np.array(f(wrist), float)
            if seated:
                w = w + (0, -SEAT, 0.02)
            rig.reach(side, w, f(point), f(palm), f(pole))
    if seated:
        for s in ('Left', 'Right'):
            L[s + 'UpperLeg'], L[s + 'LowerLeg'] = xyz(-1.5), xyz(1.5)
    if name == 'stand':
        both((-0.17, 0.80, 0.045), (0.05, -1, 0.12), (1, 0, 0.1), (-0.6, 0, -1))
    elif name == 'hips':  # 손을 앞으로 모으고 선 자세
        both((-0.03, 0.86, 0.17), (0.55, -0.7, 0.2), (0.3, 0.1, -1), (-1, -0.4, -0.2))
    elif name in ('raised', 'stretch'):
        if name == 'raised':
            both((-0.20, 1.72, 0.02), (0.15, 1, 0), (0.2, 0, 1), (-1, 0, -0.3))
        else:
            L['Spine'] = xyz(-0.08)
            both((-0.23, 1.4, -0.06), (0.3, 1, 0), (0.2, 0, 1), (-1, 0, -0.5))
    elif name == 'typing':
        L['Spine'], L['Neck'], L['Head'] = xyz(0.05), xyz(0.05), xyz(0.08)
        both((-0.085, 0.797, 0.325), (0.2, -0.04, 1), (0.08, -1, -0.05), (-0.5, -1, -0.15))
    elif name == 'desk':
        rig.reach('Right', (-0.098, 0.795 - SEAT, 0.225), (0.94, -0.07, 0.34), (-0.06, -1, 0.04), (-0.7, -1, -0.2))
        rig.reach('Left', (0.085, 0.762 - SEAT, 0.225), (-0.9, -0.02, 0.42), (-0.04, -1, 0), (0.7, -1, -0.2))
    elif name == 'asleep':
        # 팔을 포개 얹고 그 위에 머리를 옆으로 기댄다
        L['Hips'] = xyz(0.2)
        for s in ('Left', 'Right'):
            L[s + 'UpperLeg'] = xyz(-1.7)
        L['Spine'], L['Chest'], L['UpperChest'] = xyz(0.36), xyz(0.28), xyz(0.18)
        L['Neck'], L['Head'] = xyz(0.12, 0.35, 0.1), xyz(0.12, 0.5, 0.3)
        L['LeftShoulder'], L['RightShoulder'] = xyz(0, -0.2, 0.12), xyz(0, 0.2, -0.12)
        rig.reach('Right', (0.10, 0.775 - SEAT, 0.44), (1, -0.02, 0.15), (0, -1, 0), (-1, -0.45, 0.2))
        rig.reach('Left', (-0.09, 0.80 - SEAT, 0.37), (-1, 0.02, 0.2), (0, -1, 0), (1, -0.45, 0.2))
    rig.solve()
    return rig.matrices()


def skin(P, W, names, mats):
    """P(앱 좌표)를 뼈를 따라 움직인다"""
    R = np.stack([mats[b][0] for b in names])
    t = np.stack([mats[b][1] for b in names])
    A = np.einsum('vb,bij->vij', W, R)
    return np.einsum('vij,vj->vi', A, P) + W @ t, A
