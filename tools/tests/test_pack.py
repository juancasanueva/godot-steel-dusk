"""The container that the game reads: what goes in comes out again."""
import json
import struct

import numpy as np
import pytest
import zstandard

from mapgen.pack import Pack


def read(path):
    """The same steps as src/map/map_file.gd."""
    raw = path.read_bytes()
    assert raw[:4] == b"SDM1"
    size = struct.unpack_from("<I", raw, 4)[0]
    header = json.loads(raw[8:8 + size])

    def blob(name):
        offset, length, full, packed = header["toc"][name]
        part = raw[8 + size + offset:8 + size + offset + length]
        out = zstandard.ZstdDecompressor().decompress(part) if packed else part
        assert len(out) == full
        return out

    return header, blob


def filled():
    pack = Pack()
    pack.meta = {"name": "Görlitz", "half": 1792.0}
    pack.put("grid", np.arange(5000, dtype=np.float32).reshape(50, 100)[:, ::2])
    pack.put("nothing", b"")
    pack.put("picture", b"already small", False)
    pack.put("last", np.array([1, 2, 3], np.uint16))
    return pack


def test_a_map_reads_back_as_it_was_written(tmp_path):
    path = tmp_path / "maps" / "test.map"
    size = filled().write(path)
    assert size == path.stat().st_size
    header, blob = read(path)
    assert header["name"] == "Görlitz" and header["half"] == 1792.0
    assert set(header["toc"]) == {"grid", "picture", "last"}
    assert (np.frombuffer(blob("grid"), np.float32) == np.arange(0, 5000, 2)).all()
    assert blob("picture") == b"already small"
    assert np.frombuffer(blob("last"), np.uint16).tolist() == [1, 2, 3]


def test_a_failed_write_keeps_the_map_that_was_there(tmp_path):
    path = tmp_path / "test.map"
    filled().write(path)
    before = path.read_bytes()
    broken = filled()
    broken._blobs[1] = "not bytes"
    with pytest.raises(TypeError):
        broken.write(path)
    assert path.read_bytes() == before
    assert list(tmp_path.iterdir()) == [path]
