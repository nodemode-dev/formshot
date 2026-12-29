# Ocean blue glazed tile, 80 cm across: laid in a plain grid, each tile pressed with a round dish and a ring, glaze pooled dark in the hollows
vary  = 0.5        # how much one tile differs from the next
pool  = 0.6        # dark glaze along the edges
@pixel(units=1, out="height id uv dish")
def lay(x, y):
    i, j = floor(x * 4), floor(y * 4)
    a, b = x * 4 - i, y * 4 - j
    e = min(min(a, 1 - a), min(b, 1 - b)) / 4 + 0.0006 * fbm(x * 9, y * 9, 1, 1, 3)
    p, q = abs(a - 0.5), abs(b - 0.5)
    d = sqrt(p * p + q * q)
    return smoothstep(e, 0.002, 0.0072), 1 + i + 4 * j, (a, b), max(smoothstep(d, 0.3, 0.12), 0.9 * smoothstep(abs(d - 0.38), 0.03, 0.01))
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#0f2f47"), (0.33, "#143f5c"), (0.67, "#1f5f80"), (1.0, "#3b86a5")]) * (0.8 + 0.4 * d.tone)
glaze = glaze * (1 - 0.55 * pool * max(1 - t.height.smoothstep(0.3, 1), t.dish))
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.014, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height - 0.45 * t.dish * face + 0.1 * q * face + 0.03 * flow * face))
