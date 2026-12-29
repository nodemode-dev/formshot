# Pixel wall, 2 m across: thousands of small matt squares in sunset colours, each a slightly different height
steps_ = 0.6       # difference in height
t    = tiles(count=(40, 40), gap=0.0008, bevel=0.0012, align="edge", seed=1)
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
@pixel(units=40, out="tone")
def cell_tone(x, y):
    i, j = floor(x) + 0.5, floor(y) + 0.5
    return clamp(0.5 + 0.55 * noise(i, j, 14, 9, 4) + 0.2 * noise(i, j, 5, 5, 5), 0, 1)
c    = cell_tone()
col  = ramp((c.tone + 0.16 * (r - 0.5)).clamp(), [(0, "#26234f"), (0.2, "#5a2f7a"), (0.38, "#a83a78"), (0.55, "#e2574f"), (0.72, "#f39a4a"), (0.88, "#f9d27a"), (1, "#fbf0cf")])
fine = fbm(freq=128, octaves=3, gain=0.95, seed=6)
face = t.height.smoothstep(0.1, 0.5)
material(relief=0.018, tile_size=2.0, base=surface(albedo=mix("#1b1a20", col * (0.88 + 0.2 * fine), face), roughness=0.62 + 0.12 * q, height=face * (0.35 + steps_ * q)))
