# Mustard glazed tile, 1 m across: each course a third further on, glaze pooled dark along the edges
vary  = 0.5        # how much one tile differs from the next
pool  = 0.6        # dark glaze along the edges
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 9
    j = floor(v)
    u = x * 3 + 0.3333 * (j % 3)
    i = floor(u)
    a, b = u - i, v - j
    e = min(min(a, 1 - a) / 3, min(b, 1 - b) / 9) + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    return smoothstep(e, 0.002, 0.01), 1 + i % 3 + 3 * j, (a, b)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#9a6c16"), (0.33, "#b07f1f"), (0.67, "#c79530"), (1.0, "#d9ae4e")]) * (0.8 + 0.4 * d.tone)
glaze = glaze * (1 - 0.55 * pool * (1 - t.height.smoothstep(0.3, 1)))
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=1, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face))
