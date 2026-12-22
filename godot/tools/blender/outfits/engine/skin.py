"""뼈 무게. 살갗의 무게를 옷으로 옮기고 다듬는다."""
import numpy as np


def transfer(body, q, times=8, tidy=4):
    W = body.weights(q.P)
    for _ in range(times):
        W = W + 0.5 * (q.average(W) - W)
    return limit(W, tidy)


def limit(W, most=4):
    """점마다 큰 것 네 개만 남기고 합을 1로 맞춘다"""
    W = np.where(W < 0.012, 0, W)
    if W.shape[1] > most:
        cut = np.sort(W, 1)[:, -most][:, None]
        W = np.where(W < cut, 0, W)
    return W / np.maximum(W.sum(1, keepdims=True), 1e-9)
