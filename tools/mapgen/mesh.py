"""Growable vertex buffers in Godot space (x east, y up, z south, clockwise front faces)."""

from __future__ import annotations

import numpy as np


class MeshBuilder:
    def __init__(self) -> None:
        self._pos: list[np.ndarray] = []
        self._nrm: list[np.ndarray] = []
        self._uv: list[np.ndarray] = []
        self._c0: list[np.ndarray] = []
        self._c1: list[np.ndarray] = []
        self._idx: list[np.ndarray] = []
        self.count = 0

    def add(self, pos, nrm, uv, c0, c1, idx) -> None:
        """pos and nrm are already in Godot space. c0 and c1 broadcast over the vertices."""
        n = len(pos)
        if n == 0 or len(idx) == 0:
            return
        self._pos.append(np.asarray(pos, np.float32).reshape(n, 3))
        self._nrm.append(np.broadcast_to(np.asarray(nrm, np.float32), (n, 3)))
        self._uv.append(np.broadcast_to(np.asarray(uv, np.float32), (n, 2)))
        self._c0.append(np.broadcast_to(np.asarray(c0, np.uint8), (n, 4)))
        self._c1.append(np.broadcast_to(np.asarray(c1, np.uint8), (n, 4)))
        self._idx.append(np.asarray(idx, np.int32).ravel() + self.count)
        self.count += n

    def quad(self, a, b, c, d, nrm, uv, c0, c1) -> None:
        """Counter-clockwise a, b, c, d when seen from the front."""
        self.add([a, b, c, d], nrm, uv, c0, c1, [0, 2, 1, 0, 3, 2])

    @staticmethod
    def _cat(parts, width, dtype):
        return np.concatenate(parts) if parts else np.zeros((0, width), dtype)

    def positions(self) -> np.ndarray:
        return self._cat(self._pos, 3, np.float32)

    def indices(self) -> np.ndarray:
        return np.concatenate(self._idx) if self._idx else np.zeros(0, np.int32)

    def arrays(self, ground: float = 1.0, height: float = 1.0) -> dict[str, np.ndarray]:
        """The finished buffers, enlarged by one factor on the ground and another in height."""
        grow = np.array([ground, height, ground], np.float32)
        pos = self.positions() * grow
        nrm = self._cat(self._nrm, 3, np.float32)
        if ground != height:
            nrm = nrm / grow
            nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-6)
        pos[:, [0, 2]] = np.round(pos[:, [0, 2]] * 64) / 64
        pos[:, 1] = np.round(pos[:, 1] * 256) / 256
        return {
            "pos": pos,
            "nrm": np.round(nrm * 127) / 127,
            "uv": np.round(self._cat(self._uv, 2, np.float32) * 256) / 256,
            "c0": self._cat(self._c0, 4, np.uint8),
            "c1": self._cat(self._c1, 4, np.uint8),
            "idx": self.indices(),
        }
