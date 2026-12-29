# Toon crystals, 1 m across: tall six-sided shards standing in overlapping rows, turquoise to violet, flat bright facets, white edges
glow = 0.4         # inner light
@pixel(units=8, out="height id face edge_ t")
def shards(x, y):
    best, me, fc, ed, tt = 0, 0, 0, 0, 0
    p = y / 2 + 0.45
    for k in range(4):
        j = floor(p) + k - 1
        jj = j % 4
        for m in range(3):
            i = floor(x + 0.5 * (jj % 2)) + m - 1
            ii = i % 8
            ln = 1.2 + 1.3 * rnd(ii, jj, 411)
            d = j + 1 - p
            c = x + 0.5 * (jj % 2) - i - 0.5 - 0.3 * (rnd(ii, jj, 412) - 0.5) - 0.5 * (rnd(ii, jj, 413) - 0.5) * d
            w = 0.42 + 0.22 * rnd(ii, jj, 414)
            z = d - ln + 0.55 * abs(c + 0.12) / w + 0.35
            if d > 0 and abs(c) < w and z < 0.35:
                q = c / w
                f = (q > -0.35) + (q > 0.45)
                if z > 0:
                    f += 3
                hh = 0.3 + 0.26 * d - 0.12 * rnd(ii, jj, 415) - 0.25 * max(-0.35 - q, max(q - 0.45, 0)) - 0.3 * max(z, 0)
                if hh > best:
                    e = min(abs(q + 0.35), abs(q - 0.45)) * w
                    if z > 0:
                        e = 1
                    e = min(e, min(abs(z) * 0.7, min(w - abs(c), 1)))
                    best, me, fc, ed, tt = hh, 1 + ii + 8 * jj, f, smoothstep(e, 0.035, 0.018), d / ln
    return best, me, fc, ed, tt
s    = shards()
r    = tile_random(s.id, seed=416).value
brush = warp(fbm(freq=9, octaves=3, gain=0.45, seed=417), amount=0.03, freq=8, seed=418)
hue  = ramp(r, [(0, "#2fa8b8"), (0.3, "#4f86d0"), (0.6, "#7a62cc"), (0.85, "#3fc0a8")], interpolation="constant")
sh   = ramp(s.face / 5, [(0, "#d8d8d8"), (0.15, "#b0b0b0"), (0.35, "#7c7c7c"), (0.55, "#f0f0f0"), (0.75, "#e0e0e0"), (0.95, "#a4a4a4")], interpolation="constant")
col  = mix(hue * sh * 1.25, "#dff4f5", s.edge_ * 0.8)
col  = mix(col, "#e6f7f5", brush.smoothstep(0.62, 0.64) * 0.35)
material(relief=0.09, tile_size=1.0, base=surface(albedo=mix("#28305c", col, s.height.smoothstep(0.02, 0.1)), roughness=0.16 + 0.2 * brush, height=s.height, emissive=hue * (1 - s.t).clamp() * glow * 0.9))
