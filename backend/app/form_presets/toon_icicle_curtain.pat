# Toon icicles, 1.6 m across: long tapering icicles hanging from lumpy snow ledges, pale blue to white, one bright streak down each
@pixel(units=12, out="height id a t")
def ice(x, y):
    best, me, aa, tt = 0, 0, 0, 0
    p = y / 3 + 0.45
    for k in range(3):
        j = floor(p) + k - 2
        jj = j % 4
        d = p - j
        sn = 0.17 + 0.07 * noise(x, y, 1.1, 1.1, 409 + jj) + 0.05 * noise(x, y, 0.45, 0.45, 413 + jj)
        if d > -0.06 and d < sn:
            hh = 0.62 + 0.25 * sqrt(clamp((sn - d) / 0.23 * (d + 0.06) / 0.05, 0, 1))
            if hh > best:
                best, me, aa, tt = hh, 90 + jj, 9, 0
        for m in range(3):
            i = floor(x + 0.37 * jj) + m - 1
            ii = i % 12
            ln = 1.15 + 0.75 * rnd(ii, jj, 401)
            c = x + 0.37 * jj - i - 0.5 - 0.3 * (rnd(ii, jj, 402) - 0.5)
            w = (0.5 + 0.2 * rnd(ii, jj, 403)) * (1 - (d / ln) ** 1.4) * (1 + 0.1 * sin(d * 14 + 6 * rnd(ii, jj, 404)))
            if d > 0 and d < ln and abs(c) < w:
                q = c / max(w, 0.02)
                hh = 0.12 + 0.3 * d + 0.1 * rnd(ii, jj, 405) + 0.45 * w * sqrt(1 - q * q)
                if hh > best:
                    best, me, aa, tt = hh, 1 + ii + 12 * jj, q, d / ln
    return best, me, aa, tt
clear = 0.6        # clear and glossy ice
s    = ice()
r    = tile_random(s.id, seed=406).value
brush = warp(aniso_noise(scale=(30, 6), octaves=2, seed=407), amount=0.02, freq=6, seed=408)
col  = ramp((0.5 - 0.42 * s.a + 0.3 * (s.t - 0.5) + 0.16 * r), [(0, "#4f8fc8"), (0.25, "#78b4e0"), (0.45, "#a4d4ee"), (0.68, "#cdeaf5")], interpolation="constant")
shine = (0.13 - abs(s.a + 0.38)).smoothstep(0, 0.03) * brush.smoothstep(0.36, 0.44) * (1 - s.t.smoothstep(0.75, 0.85))
snow = (s.a - 5).smoothstep(0, 0.1)
col  = mix(mix(col, "#f0f2ee", shine), "#3a6ea8", (abs(s.a) - 0.86).smoothstep(0, 0.06) * 0.6)
col  = mix(col, mix("#cfe0ee", "#eef0ee", brush.smoothstep(0.42, 0.5)), snow)
material(relief=0.07, tile_size=1.6, base=surface(albedo=mix("#2f5c94", col, s.height.smoothstep(0.02, 0.12)), roughness=mix(0.4 - 0.32 * clear + 0.1 * brush, 0.8, snow), height=s.height, emissive="#5fb4ee" * s.t * 0.12))
