"""Read and write .glb files with numpy (no Blender): every accessor as an array,
node world transforms, and a writer that packs whatever is still referenced."""
import json
import struct

import numpy as np

DTYPE = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
CODE = {np.dtype(v): k for k, v in DTYPE.items()}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}
TYPE = {1: "SCALAR", 2: "VEC2", 3: "VEC3", 4: "VEC4"}


class Glb:
    def __init__(self, path):
        b = open(path, "rb").read()
        assert b[:4] == b"glTF", path
        off = 12
        self.js, self.bin = None, b""
        while off < len(b):
            ln, ty = struct.unpack_from("<II", b, off)
            d = b[off + 8:off + 8 + ln]
            off += 8 + ln
            if ty == 0x4E4F534A:
                self.js = json.loads(d)
            elif ty == 0x004E4942:
                self.bin = d
        js = self.js
        assert not any(e in js.get("extensionsUsed", []) for e in ("KHR_draco_mesh_compression", "EXT_meshopt_compression")), path
        # Every accessor decoded; new ones are appended to both lists.
        self.acc = [self._read(a) for a in js.get("accessors", [])]
        self.img_bytes = {}
        for i, im in enumerate(js.get("images", [])):
            if "bufferView" in im:
                bv = js["bufferViews"][im["bufferView"]]
                o = bv.get("byteOffset", 0)
                self.img_bytes[i] = self.bin[o:o + bv["byteLength"]]

    def _read(self, a):
        assert "sparse" not in a
        n = NCOMP[a["type"]]
        dt = np.dtype(DTYPE[a["componentType"]])
        if "bufferView" not in a:
            return np.zeros((a["count"], n), dt)
        bv = self.js["bufferViews"][a["bufferView"]]
        o = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0) or dt.itemsize * n
        if stride == dt.itemsize * n:
            return np.frombuffer(self.bin, dt, a["count"] * n, o).reshape(a["count"], n).copy()
        raw = np.frombuffer(self.bin, np.uint8, stride * (a["count"] - 1) + dt.itemsize * n, o)
        idx = (np.arange(a["count"])[:, None] * stride + np.arange(dt.itemsize * n)[None, :]).ravel()
        return raw[idx].view(dt).reshape(a["count"], n).copy()

    def add_accessor(self, arr, normalized=False):
        arr = np.ascontiguousarray(arr)
        if arr.ndim == 1:
            arr = arr[:, None]
        a = {"componentType": CODE[arr.dtype], "count": int(arr.shape[0]), "type": TYPE[arr.shape[1]]}
        if normalized:
            a["normalized"] = True
        self.js.setdefault("accessors", []).append(a)
        self.acc.append(arr)
        return len(self.acc) - 1

    def world_matrices(self):
        """Node index -> 4x4 world matrix (column vectors: p' = M @ p)."""
        js = self.js
        nodes = js.get("nodes", [])
        out = {}

        def local(n):
            if "matrix" in n:
                return np.array(n["matrix"], np.float64).reshape(4, 4).T
            t = np.array(n.get("translation", [0, 0, 0]), np.float64)
            x, y, z, w = n.get("rotation", [0, 0, 0, 1])
            s = np.array(n.get("scale", [1, 1, 1]), np.float64)
            r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                          [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                          [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            m = np.eye(4)
            m[:3, :3] = r * s[None, :]
            m[:3, 3] = t
            return m

        def walk(i, parent):
            m = parent @ local(nodes[i])
            out[i] = m
            for c in nodes[i].get("children", []):
                walk(c, m)

        roots = set(range(len(nodes)))
        for n in nodes:
            roots -= set(n.get("children", []))
        for i in sorted(roots):
            walk(i, np.eye(4))
        return out

    def save(self, path):
        js = self.js
        used = []

        def ref(i):
            if i not in used:
                used.append(i)
            return i

        for m in js.get("meshes", []):
            for p in m["primitives"]:
                for k in p["attributes"]:
                    ref(p["attributes"][k])
                if "indices" in p:
                    ref(p["indices"])
                for t in p.get("targets", []):
                    for k in t:
                        ref(t[k])
        for an in js.get("animations", []):
            for s in an["samplers"]:
                ref(s["input"])
                ref(s["output"])
        for sk in js.get("skins", []):
            if "inverseBindMatrices" in sk:
                ref(sk["inverseBindMatrices"])
        used.sort()
        remap = {old: new for new, old in enumerate(used)}
        index_accs = {p["indices"] for m in js.get("meshes", []) for p in m["primitives"] if "indices" in p}
        vertex_accs = {a for m in js.get("meshes", []) for p in m["primitives"] for a in p["attributes"].values()}
        blob = bytearray()
        views, accs = [], []
        for old in used:
            arr = self.acc[old]
            a = dict(js["accessors"][old])
            for k in ("bufferView", "byteOffset", "min", "max"):
                a.pop(k, None)
            while len(blob) % 4:
                blob.append(0)
            v = {"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes}
            if old in index_accs:
                v["target"] = 34963
            elif old in vertex_accs:
                v["target"] = 34962
            blob += arr.tobytes()
            a["bufferView"] = len(views)
            a["count"] = int(arr.shape[0])
            if arr.dtype == np.float32 or old in index_accs:
                a["min"] = [float(x) if arr.dtype == np.float32 else int(x) for x in arr.min(0)]
                a["max"] = [float(x) if arr.dtype == np.float32 else int(x) for x in arr.max(0)]
            views.append(v)
            accs.append(a)
        for i, im in enumerate(js.get("images", [])):
            if i in self.img_bytes:
                while len(blob) % 4:
                    blob.append(0)
                views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(self.img_bytes[i])})
                blob += self.img_bytes[i]
                im["bufferView"] = len(views) - 1
        while len(blob) % 4:
            blob.append(0)
        for m in js.get("meshes", []):
            for p in m["primitives"]:
                p["attributes"] = {k: remap[v] for k, v in p["attributes"].items()}
                if "indices" in p:
                    p["indices"] = remap[p["indices"]]
                for t in p.get("targets", []):
                    for k in t:
                        t[k] = remap[t[k]]
        for an in js.get("animations", []):
            for s in an["samplers"]:
                s["input"], s["output"] = remap[s["input"]], remap[s["output"]]
        for sk in js.get("skins", []):
            if "inverseBindMatrices" in sk:
                sk["inverseBindMatrices"] = remap[sk["inverseBindMatrices"]]
        js["accessors"] = accs
        js["bufferViews"] = views
        js["buffers"] = [{"byteLength": len(blob)}]
        self.acc = [self.acc[i] for i in used]
        text = json.dumps(js, separators=(",", ":")).encode()
        while len(text) % 4:
            text += b" "
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(text) + 8 + len(blob)))
            f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
            f.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
