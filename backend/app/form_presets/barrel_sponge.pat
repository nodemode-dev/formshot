# Sea sponge, living, 40 cm across: golden chimneys with round open mouths, walls riddled with pores and rough ridges
mouths = 0.6       # depth of the mouths
@pixel(units=5, out="wall mouth id")
def tubes(x, y):
    best, mo, me = 0, 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 5, j % 5
        dx, dy = x - i - 0.1 - 0.8 * rnd(u, v, 2191), y - j - 0.5 - 0.4 * (rnd(u, v, 2192) - 0.5)
        r = 0.42 + 0.28 * rnd(u, v, 2193)
        d = hypot(dx, dy) / r + 0.12 * fbm(x, y, 0.35, 0.35, 2194, 3)
        h = (0.45 + 0.55 * rnd(u, v, 2195)) * smoothstep(d, 1.1, 0.5)
        if h > best:
            best, me = h, 1 + u + 5 * v
            mo = smoothstep(d, 0.44, 0.3)
    return best, mo, me
s    = tubes()
pore = worley(scale=60, bend=0.5, seed=2201)
hole = (0.42 - pore.f1).smoothstep(0, 0.2)
rag  = fbm(freq=26, octaves=5, gain=0.7, mode="ridged", seed=2202)
fine = fbm(freq=100, octaves=4, gain=0.9, seed=2203)
r    = tile_random(s.id, seed=2204).value
col  = mix("#b8771f", "#eec04a", 0.45 * s.wall + 0.3 * fine + 0.25 * r) * (1 - 0.45 * hole)
col  = mix(col, "#4a2f14", s.mouth * 0.85)
material(relief=0.13, tile_size=0.4, base=surface(albedo=col, roughness=0.88, height=s.wall - (0.3 + 0.6 * mouths) * s.wall * s.mouth + 0.12 * rag - 0.07 * hole))
