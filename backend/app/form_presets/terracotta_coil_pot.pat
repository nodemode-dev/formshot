# Coil-built terracotta, 24 cm across: rolls of red clay stacked by hand, pinched together with thumb marks, small cracks, grog and dust
pinch = 0.5        # depth of the thumb marks
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=9, out="coil id thumb")
def rolls(x, y):
    v = y + 0.13 * sin(0.6981 * x + 1) + 0.09 * noise(x, y, 2.5, 6, 356)
    j = floor(v)
    f = v - j - 0.5
    m = j % 9
    u = x * 1.1111 + 7 * rnd(m, 1, 364)
    i = floor(u)
    c = hypot((u - i - 0.5 + 0.25 * (rnd(i % 10, m, 375) - 0.5)) / 0.36, (f - 0.42) / 0.3)
    return sqrt(max(1 - (f / 0.54) ** 2, 0)), 1 + m, smoothstep(c, 1, 0.2)
p    = rolls()
r    = tile_random(p.id, seed=382).value
d    = fine_detail(size=0.025, specks=0.5, pits=0.4, cracks=0.3, seed=391)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=399)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=410)
grog = scatter(count=900, shape="chip", size=0.0042, scale=(0.2, 1), seed=417)
bloom = (0.7 * soft + 0.3 * fine - 0.52).smoothstep(0, 0.12)
material(relief=0.022, tile_size=0.24, base=surface(albedo=(mix(mix(ramp(0.4 * r + 0.4 * soft + 0.2 * p.coil, [(0.1, "#93472a"), (0.5, "#b8653d"), (0.95, "#d68c60")]) * (0.55 + 0.9 * d.tone), "#e2cbb0", 0.3 * bloom), "#6b3420", grog.height * 0.5)) * (1 - 0.4 * vary * tile_random(p.id, seed=426).value),
    roughness=0.88, height=(0.8 * p.coil - 0.35 * pinch * p.thumb + 0.05 * d.height + 0.04 * grog.height) * (0.4 + 1.2 * depth)))
