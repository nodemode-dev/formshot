"""Live link messages from plain scene data: Z up to Y up metres, packed buffers, change tracking."""

import array
import base64
import hashlib
import math
import sys
import time

Z_UP_TO_Y_UP = (
    (1.0, 0.0, 0.0, 0.0),
    (0.0, 0.0, 1.0, 0.0),
    (0.0, -1.0, 0.0, 0.0),
    (0.0, 0.0, 0.0, 1.0),
)


class Mesh:
    __slots__ = ("positions", "normals", "uvs", "indices", "triangle_slots")

    def __init__(self, positions, normals=None, uvs=None, indices=None, triangle_slots=None):
        self.positions = _floats(positions)
        self.normals = _floats(normals)
        self.uvs = _floats(uvs)
        self.indices = None if indices is None else array.array("I", indices)
        self.triangle_slots = triangle_slots

    @property
    def vertex_count(self):
        return len(self.positions) // 3


class Part:
    __slots__ = ("key", "name", "parent", "matrix", "mesh", "materials", "metadata")

    def __init__(self, key, name, matrix, parent=None, mesh=None, materials=None, metadata=None):
        self.key = key
        self.name = name
        self.parent = parent
        self.matrix = matrix
        self.mesh = mesh
        self.materials = materials or []
        self.metadata = metadata or {}


def _floats(values):
    if values is None or (isinstance(values, array.array) and values.typecode == "f"):
        return values
    return array.array("f", values)


def _rows(matrix):
    if len(matrix) == 16:
        return [list(matrix[r * 4:r * 4 + 4]) for r in range(4)]
    return [list(row) for row in matrix]


def convert_matrix(matrix, unit_scale=1.0):
    rows = _rows(matrix)
    out = [[sum(Z_UP_TO_Y_UP[r][k] * rows[k][c] for k in range(4)) for c in range(4)] for r in range(4)]
    for r in range(3):
        out[r] = [v * unit_scale for v in out[r]]
    return [_clean(out[r][c]) for c in range(4) for r in range(4)]


def convert_point(point, unit_scale=1.0):
    x, y, z = point[0], point[1], point[2]
    return [_clean(x * unit_scale), _clean(z * unit_scale), _clean(-y * unit_scale)]


def convert_direction(direction):
    x, y, z = direction[0], direction[1], direction[2]
    return [x, z, -y]


def _clean(value):
    value = round(float(value), 9)
    return 0.0 if value == 0.0 else value


def pack_f32(values):
    data = values if isinstance(values, array.array) and values.typecode == "f" else array.array("f", values)
    if sys.byteorder == "big":
        data = array.array("f", data)
        data.byteswap()
    return base64.b64encode(data.tobytes()).decode("ascii")


def pack_u32(values):
    data = array.array("I", values)
    if data.itemsize != 4:
        data = array.array("L", values)
    if sys.byteorder == "big":
        data.byteswap()
    return base64.b64encode(data.tobytes()).decode("ascii")


def flip_v(uvs):
    out = array.array("f", uvs)
    out[1::2] = array.array("f", (1.0 - v for v in out[1::2]))
    return out


def split_by_slot(mesh):
    slots = mesh.triangle_slots
    if not slots or mesh.indices is None:
        return [(0, mesh)]
    used = sorted(set(slots))
    if len(used) == 1:
        return [(used[0], Mesh(mesh.positions, mesh.normals, mesh.uvs, mesh.indices))]
    out = []
    indices = mesh.indices
    for slot in used:
        remap = {}
        new_indices = array.array("I")
        for tri, tri_slot in enumerate(slots):
            if tri_slot != slot:
                continue
            for corner in indices[tri * 3:tri * 3 + 3]:
                new = remap.get(corner)
                if new is None:
                    new = remap[corner] = len(remap)
                new_indices.append(new)
        order = sorted(remap, key=remap.get)
        out.append((slot, Mesh(
            _gather(mesh.positions, order, 3),
            _gather(mesh.normals, order, 3) if mesh.normals is not None else None,
            _gather(mesh.uvs, order, 2) if mesh.uvs is not None else None,
            new_indices,
        )))
    return out


def _gather(values, order, width):
    out = array.array("f", bytes(4 * width * len(order)))
    for new, old in enumerate(order):
        out[new * width:new * width + width] = values[old * width:old * width + width]
    return out


def encode_mesh(mesh):
    payload = {"positions": pack_f32(mesh.positions)}
    count = mesh.vertex_count
    if mesh.normals is not None and len(mesh.normals) == count * 3:
        payload["normals"] = pack_f32(mesh.normals)
    if mesh.uvs is not None and len(mesh.uvs) == count * 2:
        payload["uvs"] = pack_f32(flip_v(mesh.uvs))
    if mesh.indices is not None:
        payload["indices"] = pack_u32(mesh.indices)
    return payload


def mesh_digest(payload):
    digest = hashlib.blake2b(digest_size=16)
    for name in ("positions", "normals", "uvs", "indices"):
        digest.update(name.encode("ascii"))
        digest.update(payload.get(name, "").encode("ascii"))
    return digest.hexdigest()


def clean_material(material):
    if not material:
        return None
    out = {
        "name": str(material.get("name") or "Material"),
        "base_color": [_unit(c) for c in list(material.get("base_color", (0.8, 0.8, 0.8)))[:3]],
        "metallic": _unit(material.get("metallic", 0.0)),
        "roughness": _unit(material.get("roughness", 0.5)),
    }
    opacity = material.get("opacity")
    if opacity is not None and _unit(opacity) < 1.0:
        out["opacity"] = _unit(opacity)
    emission = material.get("emission")
    if emission is not None and any(float(c) > 0.0 for c in list(emission)[:3]):
        out["emission"] = [round(max(0.0, float(c)), 6) for c in list(emission)[:3]]
    return out


def _unit(value):
    value = float(value)
    if math.isnan(value):
        return 0.0
    return round(min(1.0, max(0.0, value)), 6)


def clean_metadata(metadata):
    return {str(k): str(v) for k, v in sorted((metadata or {}).items())}


def camera_message(source, matrix, focal_length_mm, sensor_width_mm=36.0, unit_scale=1.0, distance=1.0):
    rows = _rows(matrix)
    position = convert_point([rows[0][3], rows[1][3], rows[2][3]], unit_scale)
    forward = convert_direction([-rows[0][2], -rows[1][2], -rows[2][2]])
    length = math.sqrt(sum(c * c for c in forward)) or 1.0
    reach = max(float(distance), 1e-3) * unit_scale
    target = [_clean(position[i] + forward[i] / length * reach) for i in range(3)]
    return {
        "source": source,
        "position": position,
        "target": target,
        "focal_length_mm": _clean(focal_length_mm),
        "sensor_width_mm": _clean(sensor_width_mm),
    }


class SyncBuilder:
    def __init__(self, source):
        self.source = source
        self.sent = {}
        self.object_keys = {}
        self.last_txn = 0

    def reset(self):
        self.sent.clear()
        self.object_keys.clear()

    def next_txn(self):
        self.last_txn = max(int(time.time() * 1000), self.last_txn + 1)
        return self.last_txn

    def known_name(self, key):
        entry = self.sent.get(key)
        return entry["name"] if entry else None

    def expand(self, part):
        if part.mesh is None:
            known = self.object_keys.get(part.key) or [part.key]
            out = []
            for key in known:
                suffix = self.sent.get(key, {}).get("suffix", "")
                out.append((key, part.name + suffix, None, None, suffix))
            return out
        mesh = part.mesh
        if mesh.triangle_slots is not None:
            last = len(part.materials) - 1
            slots = [min(max(s, 0), last) for s in mesh.triangle_slots] if last > 0 else None
            mesh = Mesh(mesh.positions, mesh.normals, mesh.uvs, mesh.indices, slots)
        pieces = split_by_slot(mesh)
        out = []
        for position, (slot, mesh) in enumerate(pieces):
            material = part.materials[slot] if 0 <= slot < len(part.materials) else None
            key = part.key if position == 0 else "%s#%d" % (part.key, slot)
            suffix = ""
            if len(pieces) > 1 and material and material.get("name"):
                suffix = " (%s)" % material["name"]
            out.append((key, part.name + suffix, mesh, material, suffix))
        return out

    def build(self, parts, label, complete=False, present=None, force=False):
        batch_keys = {part.key for part in parts}
        upserts = []
        sent_now = {}
        object_keys_now = {}
        for part in parts:
            matrix = [float(v) for v in part.matrix]
            metadata = clean_metadata(part.metadata)
            parent = part.parent if part.parent in batch_keys or part.parent in self.sent else None
            pieces = self.expand(part)
            object_keys_now[part.key] = [piece[0] for piece in pieces]
            for key, name, mesh, material, suffix in pieces:
                previous = self.sent.get(key)
                if mesh is None and previous is None:
                    continue
                upsert = {"key": key, "name": name, "parent": parent, "matrix": matrix}
                digest = previous["digest"] if previous else None
                if mesh is not None:
                    payload = encode_mesh(mesh)
                    digest = mesh_digest(payload)
                    if force or previous is None or previous["digest"] != digest:
                        upsert["mesh"] = payload
                if previous is None or force:
                    cleaned = clean_material(material)
                    if cleaned:
                        upsert["material"] = cleaned
                if metadata:
                    upsert["metadata"] = metadata
                state = {"name": name, "parent": parent, "matrix": matrix, "metadata": metadata, "digest": digest,
                         "suffix": suffix}
                sent_now[key] = state
                changed = force or complete or previous is None or "mesh" in upsert or any(
                    previous[field] != state[field] for field in ("name", "parent", "matrix", "metadata"))
                if changed:
                    upserts.append(upsert)
        deletes = []
        for object_key, keys in object_keys_now.items():
            for old in self.object_keys.get(object_key, []):
                if old not in keys:
                    deletes.append(old)
        if complete:
            live = set(sent_now)
            deletes.extend(key for key in self.sent if key not in live and key not in deletes)
        elif present is not None:
            alive = set(present)
            for object_key, keys in self.object_keys.items():
                if object_key not in alive and object_key not in object_keys_now:
                    deletes.extend(k for k in keys if k not in deletes)
        if not upserts and not deletes and not complete:
            return None
        for key in deletes:
            self.sent.pop(key, None)
        for object_key, keys in object_keys_now.items():
            self.object_keys[object_key] = keys
        if complete:
            self.object_keys = {k: v for k, v in self.object_keys.items() if k in object_keys_now}
        elif present is not None:
            self.object_keys = {k: v for k, v in self.object_keys.items() if k in alive or k in object_keys_now}
        self.sent.update(sent_now)
        return {
            "source": self.source,
            "label": label,
            "txn": self.next_txn(),
            "complete": bool(complete),
            "upserts": upserts,
            "deletes": deletes,
        }
