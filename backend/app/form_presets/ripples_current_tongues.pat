# Tongue ripples, 1 m across: linguoid ripples of a stream bed, overlapping sand tongues with steep curved fronts
@pixel(units=7, out="h lee")
def lob(x, y):
    h, lee = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 7, gy % 7
            dx = x - gx - 0.5 - 0.55 * (rnd(a, b, 23) - 0.5)
            dy = y - gy - 0.5 - 0.55 * (rnd(a, b, 24) - 0.5)
            q, w = rnd(a, b, 25), rnd(a, b, 26)
            t = 0.0 + 6.283 * (rnd(a, b, 27) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 7
            W, L = 0.62 + 0.25 * q, 0.75 + 0.2 * w
            f = dy + 0.9 * dx * dx / W + 0.06 * noise(x, y, 0.5, 0.5, 21) - 0.28
            s = (f + L * 1.35) / (L * 1.35)
            if s > 0 and abs(dx) < W:
                z = s ** 1.3 * (1 - (dx / W) ** 4) * (0.7 + 0.4 * w) if f < 0 else (1 - f / 0.12) * (1 - (dx / W) ** 4) * (0.7 + 0.4 * w)
                if z > h:
                    h, lee = z, smoothstep(f, 0, 0.02)
    return h, lee
flow = 0.6         # height of the fronts
s    = lob()
sand = fbm(freq=128, octaves=5, gain=1.0, seed=31)
str_ = aniso_noise(scale=(90, 6), octaves=3, gain=0.6, seed=32)
mica = (white_noise(cells=512, seed=33) - 0.965).smoothstep(0, 0.02)
slow = fbm(freq=3, octaves=5, gain=0.5, seed=34)
low  = s.h.smoothstep(0.35, 0.05)
col  = mix(ramp(s.h, ["#8a7a60", "#a99775", "#c2b08c"]), "#5f5443", max(low * 0.6, s.lee * 0.35)) * (0.68 + 0.55 * sand + 0.08 * str_)
material(relief=0.055, tile_size=1, base=surface(albedo=mix(col, "#efe6cf", mica * 0.7), roughness=0.75 - 0.35 * low, height=flow * 1.2 * s.h + 0.1 * slow + 0.02 * str_ + 0.02 * sand))
