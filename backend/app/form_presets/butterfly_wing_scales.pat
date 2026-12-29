# Butterfly wing under the lens, 3 mm across: overlapping rows of toothed scales, blue sheen, black border speckled through
sheen = 0.7        # brightness of the blue
@pixel(units=14, out="height id u")
def wing(x, y):
    best, me, uu = 0, 0, 0
    for k in range(3):
        j = floor(y) + k - 2
        jj = (j + 14) % 14
        off = 0.5 * (jj % 2) + 0.2 * (rnd(jj, 1, 2) - 0.5)
        for m in range(2):
            i = floor(x - off) + m
            ii = (i + 14) % 14
            a = x - off - i + 0.12 * (rnd(ii, jj, 3) - 0.5)
            teeth = 0.09 * abs(sin(a * 9.4))
            d = y - j
            e = min(1.75 + teeth + 0.12 * rnd(ii, jj, 4) - d, 0.56 - abs(a) * (1.02 - 0.08 * d))
            if d > 0 and e > 0:
                h = 0.1 + 0.36 * d + 0.12 * (1 - (a / 0.56) ** 2) + 0.05 * rnd(ii, jj, 5)
                if h > best:
                    best, me, uu = h, 1 + ii + 14 * jj, a
    return best, me, uu
s    = wing()
r, q = tile_random(s.id, seed=6).value, tile_random(s.id, seed=7).value
rib  = 0.5 + 0.5 * sin(s.u * 90)
zone = fbm(freq=2, octaves=5, gain=0.55, seed=8)
blue = ramp(0.5 * r + 0.3 * s.height + 0.2 * rib, [(0.1, "#123a8c"), (0.5, "#2f79d6"), (0.9, "#8fd0f5")])
dark = mix("#262226", "#4a3d3a", 0.5 * r + 0.5 * rib)
col  = mix(blue, dark, (zone + 0.35 * (q - 0.5) - 0.56).smoothstep(0, 0.03))
material(relief=0.03, tile_size=0.003, base=surface(albedo=col, roughness=0.55 - 0.3 * sheen * rib, height=s.height + 0.035 * rib))
