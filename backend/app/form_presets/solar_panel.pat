# Solar panel, 1 m across: dark blue cells with cut corners, silver fingers and busbars under glass, dust along the frame
dust = 0.35        # dust on the glass
@pixel(units=6, out="cell finger bus")
def pv(x, y):
    a, b = abs(x - floor(x) - 0.5), abs(y - floor(y) - 0.5)
    e = min(0.485 - max(a, b), (0.88 - a - b) * 0.7071)
    f = abs(y * 26 - floor(y * 26) - 0.5)
    g = min(abs(x - floor(x) - 0.25), min(abs(x - floor(x) - 0.5), abs(x - floor(x) - 0.75)))
    return smoothstep(e, 0, 0.006), smoothstep(f, 0.09, 0.03), smoothstep(g, 0.014, 0.008)
p    = pv()
t    = tiles(count=(6, 6), gap=0, bevel=0, align="edge")
r    = tile_random(t.id, seed=1).value
grain = worley(scale=60, bend=0.4, seed=2)
q    = tile_random(grain.id, seed=3).value
soft = fbm(freq=5, octaves=8, gain=0.67, seed=4)
cell = mix("#1a2648", "#2c4478", 0.5 * r + 0.35 * q + 0.15 * soft)
cell = mix(cell, "#9fa9b8", p.finger * 0.35)
col  = mix("#c9ccd0", cell, p.cell)
col  = mix(col, "#d3d6da", p.bus)
film = soft.smoothstep(0.42, 0.75) * dust
material(relief=0.0006, tile_size=1.0, base=surface(albedo=mix(col, "#a69a88", film * 0.6), roughness=0.06 + 0.45 * film, height=0.5 + 0.06 * fbm(freq=6, octaves=2, seed=5) + 0.05 * p.bus))
