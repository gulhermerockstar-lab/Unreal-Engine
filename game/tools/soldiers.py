#!/usr/bin/env python3
"""Prepara os personagens do 3D Game Maker (Pagespool) para o jogo.
   python3 tools/soldiers.py entrada.glb saida.glb --pele=a9785a --manga=3b3d33 [--alcas] [--coldre]
Tira as animações (o jogo move o esqueleto sozinho), veste braços e mãos (manga e luva), dá ao
equipamento coordenadas para a trama do tecido e, se pedido, deita as alças e encosta o coldre na perna."""
import json, struct, sys
import numpy as np

src, out = sys.argv[1:3]
raw = open(src, "rb").read()
n = struct.unpack("<I", raw[12:16])[0]
doc = json.loads(raw[20:20 + n])
binary = bytearray(raw[28 + n:])
doc.pop("animations", None)
KIND = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read(i):
    a = doc["accessors"][i]
    v = doc["bufferViews"][a["bufferView"]]
    kind, wide = np.dtype(KIND[a["componentType"]]), WIDE[a["type"]]
    at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    step = v.get("byteStride", kind.itemsize * wide)
    rows = np.lib.stride_tricks.as_strided(np.frombuffer(bytes(binary), np.uint8, offset=at),
                                           (a["count"], kind.itemsize * wide), (step, 1)) if a["count"] else None
    return np.ascontiguousarray(rows).view(kind).reshape(a["count"], wide).copy()


chunks, views = [], []


def pack(data, target=None):
    at = sum(map(len, chunks))
    data = bytes(data)
    views.append({"buffer": 0, "byteOffset": at, "byteLength": len(data), **({"target": target} if target else {})})
    chunks.append(data + b"\0" * (-len(data) % 4))
    return len(views) - 1


arrays = {}
names = [doc["nodes"][j].get("name", "") for j in doc["skins"][0]["joints"]]
def linear(text):
    c = np.array([int(text[i:i + 2], 16) for i in (0, 2, 4)]) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


option = dict(x[2:].split("=") for x in sys.argv[3:] if "=" in x)
skin_tone = linear(option["pele"])
glove, sleeve = (np.minimum(linear(x) / skin_tone, 1) for x in ("1d1d1e", option["manga"]))
arm = np.array([x.startswith(("upperarm_", "lowerarm_")) for x in names])
hand = np.array([x.startswith(("hand_", "index_", "middle_", "ring_", "pinky_", "thumb_")) for x in names])
extra, weave = [], []
for mesh in doc["meshes"]:
    for part in mesh["primitives"]:
        at = part["attributes"]
        material = doc["materials"][part["material"]]["name"]
        joints, weights = read(at["JOINTS_0"]).astype(int), read(at["WEIGHTS_0"]).astype(float)
        if weights.max() > 1.5:
            weights /= weights.sum(1, keepdims=True)
        if material.endswith("_skin"):
            hands = np.clip((hand[joints] * weights).sum(1) * 2.0, 0, 1)[:, None]
            arms = np.clip((arm[joints] * weights).sum(1) * 2.0, 0, 1)[:, None]
            color = np.ones((len(hands), 4), np.float32)
            color[:, :3] = (1 - arms) + arms * sleeve
            color[:, :3] = color[:, :3] * (1 - hands) + hands * glove
            extra.append((at, color))
        if material == "matte":
            p, nor = read(at["POSITION"]), np.abs(read(at["NORMAL"]))
            way = nor.argmax(1)
            uv = np.where((way == 0)[:, None], p[:, [2, 1]], np.where((way == 1)[:, None], p[:, [0, 2]], p[:, [0, 1]]))
            weave.append((at, (uv / 0.22).astype(np.float32)))
        if "--coldre" in sys.argv and material == "matte":
            p = read(at["POSITION"])
            pick = (p[:, 0] < -0.165) & (p[:, 0] > -0.23) & (p[:, 1] > 0.64) & (p[:, 1] < 0.88)
            p[pick, 0] += 0.035
            print("coldre:", int(pick.sum()), "vértices")
            arrays[at["POSITION"]] = p
        if "--alcas" in sys.argv and material == "matte":
            p, nor = arrays.get(at["POSITION"], read(at["POSITION"])), read(at["NORMAL"])
            pick = (abs(abs(p[:, 0]) - 0.1) < 0.0302) & (abs(p[:, 1] - 1.4) < 0.102) & (abs(p[:, 2] - 0.1) < 0.0102)
            t = np.radians(-50)
            turn = np.array([[1, 0, 0], [0, np.cos(t), -np.sin(t)], [0, np.sin(t), np.cos(t)]])
            p[pick] = (p[pick] - [0, 1.4, 0.1]) @ turn.T + [0, 1.385, 0.075]
            nor[pick] = nor[pick] @ turn.T
            print("alças:", int(pick.sum()), "vértices")
            arrays[at["POSITION"]], arrays[at["NORMAL"]] = p, nor

keep = {}


def carry(i):
    if i not in keep:
        a = dict(doc["accessors"][i])
        data = arrays.get(i, read(i)).astype(KIND[a["componentType"]])
        a.pop("byteOffset", None)
        a["bufferView"] = pack(data.tobytes())
        if "min" in a:
            a["min"], a["max"] = data.min(0).tolist(), data.max(0).tolist()
        keep[i] = len(made)
        made.append(a)
    return keep[i]


made = []
for mesh in doc["meshes"]:
    for part in mesh["primitives"]:
        part["attributes"] = {k: carry(v) for k, v in part["attributes"].items()} | {}
        if "indices" in part:
            part["indices"] = carry(part["indices"])
skins = [part["attributes"] for mesh in doc["meshes"] for part in mesh["primitives"]
         if doc["materials"][part["material"]]["name"].endswith("_skin")]
for at, (_, color) in zip(skins, extra):
    made.append({"bufferView": pack(color.tobytes()), "componentType": 5126, "count": len(color), "type": "VEC4"})
    at["COLOR_0"] = len(made) - 1
for (_, uv), part in zip(weave, [q for mesh in doc["meshes"] for q in mesh["primitives"]
                                 if doc["materials"][q["material"]]["name"] == "matte"]):
    made.append({"bufferView": pack(uv.tobytes()), "componentType": 5126, "count": len(uv), "type": "VEC2"})
    part["attributes"]["TEXCOORD_1"] = len(made) - 1
for skin in doc["skins"]:
    skin["inverseBindMatrices"] = carry(skin["inverseBindMatrices"])
for image in doc.get("images", []):
    v = doc["bufferViews"][image["bufferView"]]
    image["bufferView"] = pack(binary[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])
doc["accessors"], doc["bufferViews"] = made, views
blob = b"".join(chunks)
doc["buffers"] = [{"byteLength": len(blob)}]
text = json.dumps(doc, separators=(",", ":")).encode()
text += b" " * (-len(text) % 4)
with open(out, "wb") as f:
    f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(text) + len(blob), len(text), 0x4E4F534A) + text)
    f.write(struct.pack("<II", len(blob), 0x004E4942) + blob)
print(out, 28 + len(text) + len(blob), "bytes")
