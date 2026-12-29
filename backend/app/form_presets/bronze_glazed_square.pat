# Bronze lustre glazed tile, 80 cm across: large pillowed squares and blocks of nine small ones in turn, metallic sheen that changes from tile to tile
vary  = 0.5        # how much one tile differs from the next
sheen = 0.6        # strength of the lustre
@pixel(units=1, out="height id uv")
def lay(x, y):
    i, j = floor(x * 4), floor(y * 4)
    k = 4
    if (i + j) % 2 > 0.5:
        k = 12
    p, q = floor(x * k), floor(y * k)
    a, b = x * k - p, y * k - q
    e = min(min(a, 1 - a), min(b, 1 - b)) / k + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.002, 0.014), 1 + p + 12 * q + 144 * (k == 4), (a, b)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#73563b"), (0.33, "#8b6a4a"), (0.67, "#a5815c"), (1.0, "#bf9a70")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#c9a7b8", q.smoothstep(0.6, 1) * sheen * 0.6)
glaze = mix(glaze, "#a7c0c9", q.smoothstep(0.4, 0) * sheen * 0.6)
foil = face.threshold(0.9)
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), metallic=foil, roughness=mix(0.9, 0.2 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face))
