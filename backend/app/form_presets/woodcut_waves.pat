# Woodcut waves, 30 cm across: rolling waves cut with a gouge in deep blue ink on cream, tapering white lines, claw shaped foam, plank grain in the ink
inked = 0.7        # how full the ink lies
@pixel(units=4, out="w id crest")
def sea(x, y):
    wv, me, cr = 0, 0, 0
    for k in range(4):
        j = floor(y) + k - 2
        jj = j % 4
        o = 2 * rnd(jj, 1, 1901)
        f = (x + o + 0.5 * jj) / 2
        t = f - floor(f)
        prof = 0.55 * (t ** 1.7) * (1 - smoothstep(t, 0.86, 1.0)) * 1.9
        d = y - j + prof - 0.1
        if d > 0:
            a = t * 2 - 1
            q = d * (5.6 - 1.4 * t) + 0.25 * noise(x, y, 0.8, 0.8, 1902)
            wd = 0.13 + 0.3 * smoothstep(d, 0.1, 1.0) + 0.12 * noise(x, y, 0.7, 0.3, 1903)
            g = abs(q - floor(q) - 0.5)
            ln = smoothstep(g, wd, wd - 0.07)
            n = t * 13
            fo = smoothstep(d, 0.2 + 0.14 * abs(sin(n * 3.1416)), 0.16 + 0.14 * abs(sin(n * 3.1416))) * smoothstep(t, 0.35, 0.5) * smoothstep(t, 0.97, 0.93)
            ed = smoothstep(abs(d - 0.24 - 0.14 * abs(sin(n * 3.1416))), 0.035, 0.015) * smoothstep(t, 0.35, 0.5) * smoothstep(t, 0.97, 0.93)
            wv = max(1 - ln, 0)
            wv = max(wv * (1 - fo), ed)
            wv = max(wv, smoothstep(d, 0.045, 0.025))
            me, cr = 1 + jj, fo
    return wv, me, cr
s    = sea()
gr   = warp(aniso_noise(scale=(5, 90), octaves=5, gain=0.7, seed=1904), amount=0.02, freq=3, seed=1905)
tooth = fbm(freq=60, octaves=4, gain=0.78, seed=1906)
chat = scratches(count=260, length=(0.015, 0.06), width=0.0022, angle=5, angle_spread=30, taper=1, seed=1907).smoothstep(0.2, 0.5) * (1 - s.w) * 0.45
r    = tile_random(s.id, seed=1908).value
salt = (gr * 0.8 + 0.4 * tooth - 0.72 + 0.35 * inked).smoothstep(0, 0.12)
hue  = mix("#23395c", "#33587c", r)
v    = max(s.w * salt, chat)
paper = mix("#e4d9bf", "#eee6d2", tooth)
material(relief=0.0018, tile_size=0.3, base=surface(albedo=mix(paper, hue, v * 0.95), roughness=0.82 - 0.14 * v, height=0.5 + 0.3 * tooth - 0.25 * v))
