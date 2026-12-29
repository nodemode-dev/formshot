# Panther chameleon skin, 10 cm across: granular skin in turquoise and brick red bars, a pale stripe across, larger round studs
vivid = 0.7        # strength of the colours
@pixel(units=30, out="height id big")
def grains(x, y):
    best, me, bg = 0, 0, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 30, j % 30
        big = rnd(u, v, 1311) > 0.9
        r = 0.46 + 0.14 * rnd(u, v, 1312) + 0.65 * big
        d = hypot(x - i - 0.5 - 0.5 * (rnd(u, v, 1313) - 0.5), y - j - 0.5 - 0.5 * (rnd(u, v, 1314) - 0.5))
        if d < r:
            z = sqrt(1 - (d / r) ** 2) * (0.55 + 0.45 * big) + 0.05 * rnd(u, v, 1315)
            if z > best:
                best, me, bg = z, 1 + u + 30 * v, big
    return best, me, bg
g    = grains()
r    = tile_random(g.id, seed=1321).value
bend = fbm(freq=3, octaves=3, gain=0.5, seed=1322)
bar  = warp(waves(shape="sine", freq=(3, 0)), amount=0.09, freq=2, octaves=3, seed=1323) + 0.12 * (r - 0.5)
line = (0.09 - abs(gradient(mode="linear", freq=(0, 1)) - 0.5 + 0.12 * (bend - 0.5) - 0.24)).smoothstep(0, 0.02)
teal = mix("#1f8a7c", "#58c9a8", 0.6 * r + 0.3 * g.height)
red  = mix("#9c2f24", "#d9663a", 0.6 * r + 0.3 * g.height)
col  = mix(teal, red, bar.smoothstep(0.52, 0.66))
col  = mix(col, mix("#cfe3cf", "#eef0dc", r), max(line * 0.9, g.big * (r > 0.45) * 0.55))
col  = mix(grayscale(col) * "#d8d0b8", col, 0.3 + vivid) * (0.45 + 0.6 * g.height.smoothstep(0, 0.5))
material(relief=0.028, tile_size=0.1, base=surface(albedo=col, roughness=0.55, height=g.height))
