"""Single-file container: magic, header length, JSON header, then zstd blobs."""

from __future__ import annotations

import json
import os
import struct
from collections.abc import Iterable
from pathlib import Path

import numpy as np
import zstandard

MAGIC = b"SDM1"


def write_whole(path: Path, parts: Iterable[bytes]) -> None:
    """Write a file in one step: whoever reads it finds the old or the new content, never half of it."""
    path.parent.mkdir(parents=True, exist_ok=True)
    draft = path.with_name(f"{path.name}.{os.getpid()}.part")
    try:
        with draft.open("wb") as f:
            for part in parts:
                f.write(part)
        os.replace(draft, path)
    finally:
        draft.unlink(missing_ok=True)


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
        write_whole(path, [MAGIC + struct.pack("<I", len(header)) + header, *self._blobs])
        return path.stat().st_size
