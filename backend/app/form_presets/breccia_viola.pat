# Breccia viola, 1.6 m across: torn ivory islands drawn out on a slant and hemmed with plum and violet, like clouds at dusk

plum = 0.6         # strength of the violet
@pixel(units=6, out="edge id")
def torn(x, y):
    x, y = x + 0.5 * fbm(x, y, 2, 2, 363, 4), y + 0.3 * fbm(x, y, 1.5, 1.5, 364, 4)
    i0, j0 = floor(x), floor(y)
    f1, f2, who = 9, 9, 0
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 12) % 6, (j + 12) % 6
            px, py = x - i - rnd(u, v, 365), y - j - rnd(u, v, 366)
            w = hypot((px + py) * 0.42, (py - px) * 1.15) * (0.75 + 0.6 * rnd(u, v, 367))
            if w < f1:
                f2, f1, who = f1, w, 1 + u + 6 * v
            elif w < f2:
                f2 = w
    return f2 - f1, who
t = torn()
d = fine_detail(size=0.02, specks=0.35, pits=0.05, seed=368)
own = tile_random(t.id, seed=369).value
mist = fbm(freq=6, octaves=8, gain=0.62, seed=370)
net = fbm(freq=5, octaves=9, gain=0.6, mode="ridged", seed=371).smoothstep(0.66, 0.95)
isle = mix(mix("#e9e0d2", "#d9c9bb", own), "#c9a9a4", 0.7 * mist.smoothstep(0.45, 0.7))
hem = (0.34 - t.edge).smoothstep(0, 0.3)
core = (0.09 + 0.1 * mist - t.edge).smoothstep(0, 0.05)
violet = mix("#7d4f63", "#4c3244", mist.smoothstep(0.35, 0.65))
stone = mix(isle, "#a47684", hem * plum * 0.85)
stone = mix(stone, violet, core * (0.4 + 0.6 * plum))
stone = mix(stone, "#eee7db", 0.55 * net * core)
material(relief=0.0006, tile_size=1.6, base=surface(albedo=stone * (0.68 + 0.64 * d.tone), roughness=0.12 + 0.1 * d.tone, height=0.5 + 0.1 * d.height))
