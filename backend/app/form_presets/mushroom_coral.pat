# Mushroom coral, 30 cm across: round and oval discs of knife-thin radiating blades round a central slit, lying on coral sand
blades = 0.7       # height of the blades
@pixel(units=3, out="height id blade r")
def discs(x, y):
    best, me, bl, rr = 0, 0, 0, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 3, j % 3
        dx, dy = x - i - rnd(u, v, 2131), y - j - rnd(u, v, 2132)
        th = 6.2832 * rnd(u, v, 2133)
        l, a = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
        size = 0.5 + 0.24 * rnd(u, v, 2134)
        slit = 0.18 * size
        px = l - clamp(l, -slit, slit)
        d = hypot(px, a)
        an = atan2(a, px)
        e = d / (size * (1 + 0.04 * sin(3 * an + 6 * rnd(u, v, 2135))))
        if e < 1:
            n = 44
            s = an / 6.2832 * n + 1.8 * l / size * (abs(l) < slit) + 0.4 * noise(x, y, 0.2, 0.2, 2136)
            k = 0.5 + 0.5 * cos(6.2832 * s)
            k2 = 0.5 + 0.5 * cos(6.2832 * 2 * s)
            w = max(k ** 1.5, 0.65 * k2 ** 2 * smoothstep(e, 0.35, 0.6))
            z = 0.2 + 0.45 * sqrt(1 - e ** 3) - 0.25 * smoothstep(d / size, 0.12, 0.0) + (0.08 + 0.2 * blades) * w * smoothstep(e, 0.06, 0.3) + 0.35 * rnd(u, v, 2137)
            if z > best:
                best, me, bl, rr = z, 1 + u + 3 * v, w, e
    return best, me, bl, rr
c    = discs()
r    = tile_random(c.id, seed=2141).value
sand = fine_detail(size=0.012, specks=0.8, pits=0.4, seed=2142)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=2143)
hue  = ramp(r, [(0, "#b8743e"), (0.25, "#d9c29a"), (0.5, "#8f6fa8"), (0.75, "#7f9a5a"), (1, "#c9565a")], interpolation="constant")
col  = mix(hue * 0.45, mix(hue, "#f0e8d8", 0.35 + 0.25 * fine), c.blade) * (1 - 0.35 * c.r.smoothstep(0.85, 1))
floor_ = mix("#b8a888", "#e8dcc4", sand.tone)
on   = c.height.smoothstep(0.02, 0.12)
material(relief=0.12, tile_size=0.3, base=surface(albedo=mix(floor_, col, on), roughness=0.78, height=c.height + 0.05 * sand.height * (1 - on)))
