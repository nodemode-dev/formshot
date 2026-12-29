# Wasp nest paper, 15 cm across: papery scallops laid like shells, striped grey, fawn and cream by every mouthful of wood
fray = 0.4         # torn and curling edges
@pixel(units=4, out="height id band e")
def shells(x, y):
    best, me, bd, ed = 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 1.5) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 4, j % 6
            dx = x - i - 0.5 - 0.5 * (j % 2) - 0.35 * (rnd(u, v, 1981) - 0.5)
            dy = y - (j + 0.35 * rnd(u, v, 1982)) / 1.5
            r = hypot(dx * (0.85 + 0.3 * rnd(u, v, 1983)), dy * 0.75) + 0.03 * noise(x, y, 0.35, 0.35, 1984 + u + 4 * v)
            big = 0.78 + 0.22 * rnd(u, v, 1985) + 0.05 * fray * fbm(x, y, 0.12, 0.12, 1986, 3)
            if dy > -0.1 and r < big:
                z = 0.1 + 0.5 * (r / big) + 0.12 * smoothstep(r, big - 0.12, big) + 0.12 * rnd(u, v, 1987)
                z = z * smoothstep(dy, -0.1, 0.22)
                if z > best:
                    best, me, bd, ed = z, 1 + u + 4 * v, r, big - r
    return best, me, bd, ed
s    = shells()
r    = tile_random(s.id, seed=1991).value
@pixel(units=1, out="tone line")
def stripes(x, y, b=s.band):
    v = b * 17 + 0.5 * noise(x, y, 0.06, 0.06, 1992)
    k = floor(v)
    return rnd(k, 7, 1993), smoothstep(abs(v - k - 0.5), 0.36, 0.5)
t    = stripes()
fib  = fbm(freq=70, octaves=5, gain=0.8, seed=1994)
hue  = ramp((t.tone + 0.12 * r).mod(1), [(0, "#5f6468"), (0.2, "#5f6468"), (0.24, "#ece4d0"), (0.45, "#ece4d0"), (0.49, "#9c5f38"), (0.62, "#9c5f38"), (0.66, "#dcc49c"), (0.82, "#dcc49c"), (0.86, "#8b9094"), (1, "#8b9094")])
col  = hue * (0.75 + 0.45 * fib)
material(relief=0.045, tile_size=0.15, base=surface(albedo=mix(col, "#e6dcc8", (0.05 - s.e).smoothstep(0, 0.04) * 0.5), roughness=0.93, height=s.height + 0.02 * t.line + 0.03 * fib))
