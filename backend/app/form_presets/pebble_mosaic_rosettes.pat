# Pebble mosaic, 1.2 m across: river pebbles set on edge in rings, black, white and ochre, tilted like fish round every rosette, sand between them
gap_ = 0.4         # sand between the pebbles
@pixel(units=2, out="z id lay")
def rose(x, y):
    i, j = floor(x), floor(y)
    a, b = i % 2, j % 2
    px, py = x - i - 0.5, y - j - 0.5
    r, t = hypot(px, py), atan2(py, px) / 6.2832
    if r < 0.49:
        q = r * 17
        k = floor(q)
        f = q - k - 0.5
        cnt = max(round(6.2832 * (k + 0.5) / 17 * 27), 1)
        g = t * cnt + 0.4 * f * (1 - 2 * (k % 2)) + 0.37 * k
        n = floor(g)
        u = (g - n - 0.5)
        me = 1 + k + 20 * (n % cnt) + 4000 * (a + 2 * b)
        if k < 1:
            f, u = r * 17 - 0.5, 0
            f, u, me = 0.5 * r * 34 * 0.85 - 0.0, 0, 7 + 4000 * (a + 2 * b)
            e = 1 - (r * 17 / 0.9) ** 2
        else:
            e = 1 - (f / 0.52) ** 2 - (u / (0.47 - 0.1 * gap_)) ** 2 + 0.2 * noise(x, y, 0.03, 0.03, 2061)
        ly = k % 4
        if k > 5:
            ly = (floor((t * 8 + 0.06 * k * (1 - 2 * ((a + b) % 2)) - floor(t * 8 + 0.06 * k * (1 - 2 * ((a + b) % 2)))) * 2) * 2 + 1) % 4
        return sqrt(max(e, 0)), me * (e > 0), ly
    u, v = x * 22, y * 22
    best, me = 0, 0
    for m in range(3):
        for n in range(3):
            p, q = floor(u) + m - 1, floor(v) + n - 1
            c, d = p % 44, q % 44
            e = 1 - (hypot(u - p - 0.2 - 0.6 * rnd(c, d, 2062), v - q - 0.2 - 0.6 * rnd(c, d, 2063)) / 0.66) ** 2
            if e > best:
                best, me = e, 20000 + c + 44 * d
    return sqrt(best) * 0.75, me, 3
s    = rose()
r    = tile_random(s.id, seed=2064).value
d    = fine_detail(id=s.id, size=0.015, specks=0.5, pits=0.2, seed=2065)
on   = s.z.smoothstep(0.15, 0.3)
st   = ramp(s.lay / 3, [(0, "#d8d2c4"), (0.2, "#3f4044"), (0.5, "#b88a50"), (0.85, "#8a8c88")], interpolation="constant") * (0.6 + 0.35 * r + 0.5 * d.tone)
sand = mix("#8f8068", "#b8a684", d.tone)
material(relief=0.03, tile_size=1.2, base=surface(albedo=mix(sand, st, on), roughness=mix(0.92, 0.4 + 0.16 * d.tone, on), height=max(0.25 + 0.05 * d.tone, s.z * (0.8 + 0.2 * r))))
