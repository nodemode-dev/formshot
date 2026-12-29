# Roman mosaic in rainbow style, 1.3 m across: stones laid cornerwise shade from white to rose, green and black in nested zigzag bands
vary  = 0.3       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#ddd5c0", "#dcc7b0", "#d1a892", "#b97a68", "#97503f", "#6d332c", "#432726", "#2b2a2c", "#ddd5c0", "#cdcfb4", "#aebb93", "#869a70", "#5e7750", "#40573d", "#2b3a30", "#2b2a2c"]
@pixel(units=64, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 64 * j
    k = 0
    z = abs(cx % 32 - 16)
    s = floor(cy + z) % 32
    k = floor(s / 2)
    if s > 15:
        k = floor((31 - s) / 2)
    if (floor(cy + z) % 64) > 31:
        k = k + 8 * (k < 7)
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=884).value, tile_random(t.id, seed=190).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=288)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=289)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a89c86", "#cbbfa8", fbm(freq=90, octaves=5, gain=0.8, seed=539)) * (0.8 + 0.4 * soil)
material(relief=0.004, tile_size=1.3, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
