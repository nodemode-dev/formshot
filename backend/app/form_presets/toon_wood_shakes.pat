# Toon shake roof, 1.6 m across: split wooden shakes with ragged feet hanging in crooked rows, notched grain, one nail each, grey brown to honey
crooked = 0.6      # how crooked the shakes hang
@pixel(units=8, out="height id u grain nail foot")
def shakes(x, y):
    best, me, uu, gr, nl, ft = 0, 0, 0, 0, 0, 0
    yy = y * 0.75
    for k in range(3):
        j = floor(yy) + k - 2
        jj = j % 6
        for m in range(3):
            i = floor(x - 0.5 * (jj % 2) - 0.2 * rnd(0, jj, 351)) + m - 1
            ii = i % 8
            sk = crooked * (rnd(ii, jj, 352) - 0.5)
            a = x - i - 0.5 - 0.5 * (jj % 2) - 0.2 * rnd(0, jj, 351)
            d = yy - j
            a += 0.22 * sk * (d - 0.6)
            wd = 0.42 + 0.1 * rnd(ii, jj, 353)
            cut = floor((a + 0.5) * 7)
            low = 1.38 + 0.2 * sk + 0.07 * (rnd(cut + 9 * ii, jj, 354) - 0.5)
            if d > 0 and d < low and abs(a) < wd:
                e = min(low - d, wd - abs(a))
                hh = 0.1 + 0.42 * d + 0.08 * rnd(ii, jj, 355) + 0.1 * smoothstep(e, 0, 0.05)
                if hh > best:
                    q = (a + 0.03 * noise(x, y, 0.5, 1.2, 356)) * 7
                    g = smoothstep(abs(q - floor(q) - 0.5), 0.12, 0.04) * smoothstep(noise(x, y, 0.4, 0.9, 357), -0.2, 0.1)
                    best, me, uu = hh - 0.05 * g, 1 + ii + 8 * jj, a
                    gr, nl, ft = g, smoothstep(hypot(a - 0.1, d - 0.55), 0.055, 0.04), smoothstep(low - d, 0.13, 0.09)
    return best, me, uu, gr, nl, ft
s    = shakes()
r    = tile_random(s.id, seed=358).value
brush = warp(fbm(freq=10, octaves=3, gain=0.45, seed=359), amount=0.03, freq=8, seed=360)
col  = ramp(r, [(0, "#9a7350"), (0.25, "#b58a5c"), (0.5, "#8a7564"), (0.75, "#a87c4e"), (0.9, "#77685e")], interpolation="constant")
col  = mix(col * 0.85, col * 1.1, brush.smoothstep(0.46, 0.53))
col  = mix(mix(mix(col, "#dfbb84", s.foot * 0.6), "#54392a", s.grain * 0.8), "#4a4a50", s.nail)
material(relief=0.06, tile_size=1.6, base=surface(albedo=mix("#33241d", col, s.height.smoothstep(0.02, 0.15)), roughness=0.84 - 0.3 * s.nail, height=s.height + 0.06 * s.nail))
