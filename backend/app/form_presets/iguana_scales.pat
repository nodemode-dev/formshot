# Green iguana scales, 8 cm across: flat olive and mint tiles in crooked rows round great polished shield scales
shine = 0.5        # shine of the shields
@pixel(units=18, out="height id big e")
def tilesof(x, y):
    dbest, two, me, big = 9, 9, 0, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 18, j % 18
        b = (u % 6 == 2) * (v % 6 == 2 + 0) * (rnd(u, v, 1331) > 0.25)
        off = 0.5 * (j % 2)
        dx, dy = x - i - 0.5 - off + 0.25 - 0.35 * (rnd(u, v, 1332) - 0.5), y - j - 0.5 - 0.3 * (rnd(u, v, 1333) - 0.5)
        d = (dx * 0.92) ** 2 + (dy * 1.1) ** 2 - 1.5 * b - 0.1 * rnd(u, v, 1334)
        if d < dbest:
            dbest, two, me, big = d, dbest, 1 + u + 18 * v, b
        elif d < two:
            two = d
    e = two - dbest
    return smoothstep(e, 0.02, 0.35) * (1 + 0.6 * big * smoothstep(dbest, 0.2, -1.5)), me, big, e
s    = tilesof()
r    = tile_random(s.id, seed=1341).value
fine = fbm(freq=60, octaves=6, gain=0.75, seed=1342)
wide = fbm(freq=3, octaves=4, gain=0.5, seed=1343)
col  = ramp(0.6 * r + 0.4 * wide, [(0.1, "#5a7a3a"), (0.4, "#7fa650"), (0.65, "#9ec98a"), (0.9, "#b9b98a")])
col  = mix(col, mix("#8fc4b0", "#e0e6d6", fine), s.big * 0.8) * (0.72 + 0.45 * fine)
col  = mix("#2f3a24", col, s.e.smoothstep(0.02, 0.14))
material(relief=0.026, tile_size=0.08, base=surface(albedo=col, roughness=0.6 - 0.35 * shine * s.big + 0.1 * fine, height=s.height + 0.05 * fine))
