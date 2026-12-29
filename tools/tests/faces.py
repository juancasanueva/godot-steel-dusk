"""Find surfaces that are drawn twice in the same place. On screen they flicker."""

import numpy as np
import shapely


def doubled(triangles, reach=0.06, least=0.15) -> np.ndarray:
    """Rows of (x, y, z, square metres) where two triangles face the same way, lie in one plane and overlap."""
    p = np.asarray(triangles, np.float64)
    normal = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    size = np.linalg.norm(normal, axis=1)
    p, normal = p[size > 0.02], normal[size > 0.02] / size[size > 0.02, None]
    lo, hi = p.min(1), p.max(1)
    plan = shapely.box(lo[:, 0] - reach, lo[:, 2] - reach, hi[:, 0] + reach, hi[:, 2] + reach)
    tree, pairs = shapely.STRtree(plan), []
    for start in range(0, len(p), 20000):
        a, b = tree.query(plan[start:start + 20000])
        a = a + start
        keep = (a < b) & (np.minimum(hi[a, 1], hi[b, 1]) + reach > np.maximum(lo[a, 1], lo[b, 1]))
        a, b = a[keep], b[keep]
        keep = (normal[a] * normal[b]).sum(1) > 0.9994
        pairs.append(np.stack([a[keep], b[keep]]))
    a, b = np.concatenate(pairs, 1) if pairs else np.zeros((2, 0), int)
    found = [np.zeros((0, 4))]
    for axis in range(3):
        flat = [k for k in range(3) if k != axis]
        mine = np.abs(normal[a]).argmax(1) == axis
        i, j = a[mine], b[mine]
        shared = shapely.intersection(shapely.polygons(p[i][:, :, flat]), shapely.polygons(p[j][:, :, flat]))
        area = shapely.area(shared) / np.abs(normal[i, axis])
        i, j, shared, area = (v[area > least] for v in (i, j, shared, area))
        at = np.zeros((len(i), 3))
        at[:, flat] = shapely.get_coordinates(shapely.centroid(shared)).reshape(-1, 2)

        def level(t):
            return ((normal[t] * (p[t][:, 0] - at)).sum(1)) / normal[t, axis]

        near = np.abs(level(i) - level(j)) * np.abs(normal[i, axis]) < reach
        at[:, axis] = level(i)
        found.append(np.column_stack([at, area])[near])
    return np.concatenate(found)
