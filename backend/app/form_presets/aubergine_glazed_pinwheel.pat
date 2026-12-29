# Aubergine glazed tile, 80 cm across: in four-bladed pinwheels around a pale square, glaze pooled dark along the edges
vary  = 0.5        # how much one tile differs from the next
pool  = 0.6        # dark glaze along the edges
@pixel(units=6, out="height id uv mid")
def lay(x, y):
    i, j = floor(x / 3), floor(y / 3)
    a, b = x - 3 * i, y - 3 * j
    if (i + j) % 2 > 0.5:
        a = 3 - a
    k, p, q, w, h = 4, a - 1, b - 1, 1, 1
    if a < 2 and b < 1:
        k, p, q, w, h = 0, a, b, 2, 1
    elif a >= 2 and b < 2:
        k, p, q, w, h = 1, b, a - 2, 2, 1
    elif a >= 1 and b >= 2:
        k, p, q, w, h = 2, a - 1, b - 2, 2, 1
    elif a < 1 and b >= 1:
        k, p, q, w, h = 3, b - 1, a, 2, 1
    e = min(min(p, w - p), min(q, h - q))
    return smoothstep(e, 0.012, 0.05), 1 + k + 5 * (i + 2 * j), (p / w, q / h), k == 4
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#281a2e"), (0.33, "#33203a"), (0.67, "#472d50"), (1.0, "#5d3f67")]) * (0.8 + 0.4 * d.tone)
glaze = glaze * (1 - 0.55 * pool * (1 - t.height.smoothstep(0.3, 1)))
glaze = mix(glaze, mix("#b7a3bd", "#d3c4d6", d.tone), t.mid)
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face))
