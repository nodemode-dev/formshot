# Pearl glazed tile, 80 cm across: long tiles in an upright herringbone, metallic sheen that changes from tile to tile
vary  = 0.5        # how much one tile differs from the next
sheen = 0.6        # strength of the lustre
@pixel(units=12, out="height id uv")
def lay(x, y):
    x, y = x + y, x - y
    i, j = floor(x), floor(y)
    k = (i - j) % 12
    if k < 6:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 11 - k, x - i, i, j - 11 + k, 1
    e = min(min(a, 6 - a), min(b, 1 - b))
    return smoothstep(e, 0.02, 0.02 + 0.035), 1 + o + 2 * ((s + 12) % 12 + 12 * ((t + 12) % 12)), (a / 6, b)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#c4c9cf"), (0.33, "#cdd0d2"), (0.67, "#dcdfe0"), (1.0, "#e6e4de")]) * (0.8 + 0.4 * d.tone)
glaze = mix(glaze, "#c9a7b8", q.smoothstep(0.6, 1) * sheen * 0.6)
glaze = mix(glaze, "#a7c0c9", q.smoothstep(0.4, 0) * sheen * 0.6)
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.2 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face))
