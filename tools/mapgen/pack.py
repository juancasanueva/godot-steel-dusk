"""Single-file container: magic, header length, JSON header, then zstd blobs."""

from __future__ import annotations

import json
import struct
from pathlib import Path

import numpy as np
import zstandard

MAGIC = b"SDM1"


class Pack:
    def __init__(self) -> None:
        self.meta: dict = {}
        self._toc: dict[str, list[int]] = {}
        self._blobs: list[bytes] = []
        self._offset = 0

    def put(self, name: str, data: np.ndarray | bytes, compress: bool = True) -> None:
        raw = data if isinstance(data, bytes) else np.ascontiguousarray(data).tobytes()
        if not raw:
            return
        blob = zstandard.ZstdCompressor(level=17).compress(raw) if compress else raw
        self._toc[name] = [self._offset, len(blob), len(raw), int(compress)]
        self._blobs.append(blob)
        self._offset += len(blob)

    def write(self, path: Path) -> int:
        header = json.dumps({**self.meta, "toc": self._toc}, ensure_ascii=False, separators=(",", ":")).encode()
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("wb") as f:
            f.write(MAGIC + struct.pack("<I", len(header)) + header)
            for blob in self._blobs:
                f.write(blob)
        return path.stat().st_size
