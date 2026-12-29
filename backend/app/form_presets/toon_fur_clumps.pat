# Toon fur, 60 cm across: thick pointed locks lying in overlapping rows, rust orange with cream tips, one dark stroke in each
curl = 0.5         # how much the tips curl
@pixel(units=10, out="height id a t")
def locks(x, y):
    best, me, aa, tt = 0, 0, 0, 0
    for k in range(4):
        j = floor(y) + k - 3
        jj = j % 10
        for m in range(5):
            i = floor(x) + m - 2
            ii = i % 10
            d = y - j - 0.5 * rnd(ii, jj, 431)
            ln = 1.7 + 0.8 * rnd(ii, jj, 432)
            t = d / ln
            c = x - i - 0.5 - 0.5 * (jj % 2) - 0.4 * (rnd(ii, jj, 433) - 0.5) - curl * 1.4 * (rnd(ii, jj, 434) - 0.35) * t * t
            w = 0.62 * sin(3.1416 * min(max(t, 0), 1) ** 0.62) * (1 - 0.35 * t)
            if t > 0 and t < 1 and abs(c) < w:
                q = c / w
                hh = 0.1 + 0.62 * t + 0.06 * rnd(ii, jj, 435) + 0.16 * (1 - q * q)
                if hh > best:
                    best, me, aa, tt = hh, 1 + ii + 10 * jj, q, t
    return best, me, aa, tt
s    = locks()
r    = tile_random(s.id, seed=436).value
brush = warp(aniso_noise(scale=(40, 8), octaves=2, seed=437), amount=0.03, freq=6, seed=438)
col  = ramp(r, [(0, "#b8602c"), (0.35, "#cc7434"), (0.7, "#a65228")], interpolation="constant")
col  = mix(col * 0.8, col * 1.1, (s.a + 0.5 * (brush - 0.5)).smoothstep(0.02, -0.02))
col  = mix(col, "#f0d6a6", (s.t + 0.25 * abs(s.a) + 0.25 * (brush - 0.5)).smoothstep(0.78, 0.82))
line_ = (0.1 - abs(s.a - 0.25)).smoothstep(0, 0.05) * s.t.smoothstep(0.25, 0.4) * (1 - s.t.smoothstep(0.65, 0.75))
col  = mix(mix(col, "#7a3a20", line_ * 0.7), "#6b321f", abs(s.a).smoothstep(0.84, 0.94) * 0.6)
material(relief=0.06, tile_size=0.6, base=surface(albedo=mix("#4a2418", col, s.height.smoothstep(0.05, 0.2)), roughness=0.82 + 0.08 * brush, height=s.height - 0.04 * line_))
