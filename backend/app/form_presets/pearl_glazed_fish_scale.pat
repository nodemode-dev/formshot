# Pearl glazed tile, 80 cm across: in small fish-scale fans, metallic sheen that changes from tile to tile
vary  = 0.5        # how much one tile differs from the next
sheen = 0.6        # strength of the lustre
@pixel(units=9, out="height id uv")
def lay(x, y):
    for k in range(2):
        j = floor(y * 2) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - (i + off + 0.5), y - j * 0.5
        r = hypot(dx, dy)
        if r < 0.5:
            return smoothstep(0.5 - r, 0.014, 0.014 + 0.06), 1 + (i + 9) % 9 + 9 * ((j + 2 * 9) % (2 * 9)), (dx + 0.5, dy + 0.5)
    return 0, 0, (0.5, 0.5)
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
