# Sage glazed tile, 80 cm across: in lantern shapes, glaze pooled dark along the edges
vary  = 0.5        # how much one tile differs from the next
pool  = 0.6        # dark glaze along the edges
@pixel(units=8, out="height id uv")
def lay(x, y):
    for k in range(2):
        px, py = (x - k) / 2, (y - k) / 2
        i, j = round(px), round(py)
        dx, dy = (px - i) * 2, (py - j) * 2
        w = 0.5 + 0.34 * cos(3.14159 * dy) + 0.1 * cos(9.42478 * dy)
        if abs(dx) < w:
            e = (w - abs(dx)) * 0.62
            return smoothstep(e, 0.02, 0.02 + 0.0585), 1 + k + 2 * ((i + 8) % (8 / 2) + 8 * ((j + 8) % (8 / 2))), (dx / 2 + 0.5, dy / 2 + 0.5)
    return 0, 0, (0.5, 0.5)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
flow = fbm(freq=12, octaves=6, gain=0.62, seed=4)
d    = fine_detail(id=t.id, size=0.02, specks=0.35, pits=0.2, seed=5)
face = t.height.smoothstep(0.04, 0.35)
tone = (0.5 + vary * (r - 0.5) + 0.45 * (flow - 0.5)).clamp()
glaze = ramp(tone, [(0.0, "#5c6e58"), (0.33, "#6d7f68"), (0.67, "#84967c"), (1.0, "#9dad93")]) * (0.8 + 0.4 * d.tone)
glaze = glaze * (1 - 0.55 * pool * (1 - t.height.smoothstep(0.3, 1)))
grout = mix("#8d877c", "#b9b3a6", fbm(freq=110, octaves=4, gain=0.85, seed=8))
material(relief=0.008, tile_size=0.8, base=surface(albedo=mix(grout, glaze, face), roughness=mix(0.9, 0.08 + 0.12 * flow, face), height=0.82 * t.height + 0.1 * q * face + 0.03 * flow * face))
