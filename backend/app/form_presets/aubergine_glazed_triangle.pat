# Aubergine glazed tile, 80 cm across: large triangles, every other one made of four small ones, glaze pooled dark along the edges
vary  = 0.5        # how much one tile differs from the next
pool  = 0.6        # dark glaze along the edges
@pixel(units=1, out="height id uv")
def lay(x, y):
    v = y * 4
    j = floor(v)
    b = v - j
    s = x * 4 - 0.5 * v
    i = floor(s)
    a = s - i
    n = 1 + 8 * ((i + 16) % 4 + 4 * j)
    if a + b > 1:
        e = min(min(1 - a, 1 - b), a + b - 1)
        return smoothstep(e, 0.012, 0.034), n, (a, b)
    e = min(min(a, b), 1 - a - b)
    e = min(e, min(abs(a - 0.5), min(abs(b - 0.5), abs(a + b - 0.5))))
    k = 1 + (a > 0.5) + 2 * (b > 0.5) + 3 * (a + b < 0.5)
    return smoothstep(e, 0.012, 0.034), n + k, (a, b)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#281a2e"), (0.33, "#33203a"), (0.67, "#472d50"), (1.0, "#5d3f67")]) * (0.8 + 0.4 * d.tone)
glaze = glaze * (1 - 0.55 * pool * (1 - t.height.smoothstep(0.3, 1)))
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face))
