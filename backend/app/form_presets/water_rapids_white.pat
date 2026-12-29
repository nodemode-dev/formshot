# White water rapids, 6 m across: river racing between hidden boulders, green tongues, standing waves, torn white crests streaming down
@pixel(units=4, out="h wake")
def rock_(x, y):
    h, wake = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.6 * (rnd(a, b, 53) - 0.5)
            dy = y - gy - 0.5 - 0.6 * (rnd(a, b, 54) - 0.5)
            q, w = rnd(a, b, 55), rnd(a, b, 56)
            t = 0.0 + 6.283 * (rnd(a, b, 57) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            s = 0.16 + 0.24 * q
            if w > 0.25:
                X = dx + 0.1 * noise(x, y, 0.5, 0.7, 51)
                e = hypot(X, dy * 1.3) / s
                h += 0.75 * exp(-e * e * 1.2)
                if dy > 0:
                    k = smoothstep(abs(X), s * (0.8 + 0.5 * dy), 0) * smoothstep(dy, 1.15, 0.15)
                    wake = max(wake, k)
                    h -= 0.5 * k * smoothstep(dy, 0.5, 0.1)
                ed = smoothstep(abs(abs(X) - s * (0.95 + 0.9 * max(dy, 0))), 0.1, 0) * smoothstep(dy, 1.1, 0) * smoothstep(dy, -s * 1.1, 0)
                wake = max(wake, ed * 0.9)
    return h, wake
f = vec2(fbm(freq=5, octaves=4, gain=0.55, seed=61) - 0.5, fbm(freq=5, octaves=4, gain=0.55, seed=62) - 0.5)
wild = 0.55        # how much white water
r    = rock_()
st1  = warp(aniso_noise(scale=(26, 4), octaves=5, gain=0.6, seed=63), by=f, amount=0.08)
st2  = warp(aniso_noise(scale=(70, 14), octaves=4, gain=0.65, seed=64), by=f, amount=0.06)
stand = warp(waves(shape="sine", freq=(1, 7)), by=f, amount=0.13)
boil = warp(fbm(freq=9, octaves=6, gain=0.62, mode="billow", seed=65), by=f, amount=0.08)
fo   = (r.wake * 0.95 + 0.6 * st1 + 0.3 * st2 + 0.3 * stand - 0.98 + 0.5 * wild).smoothstep(0, 0.3)
fo   = (fo * (0.55 + 0.8 * st2)).clamp()
col  = ramp(0.5 * st1 + 0.5 * stand, [(0.2, "#24484a"), (0.5, "#37706c"), (0.8, "#6aa197")])
h    = 0.5 * r.h + 0.16 * stand + 0.2 * st1 + 0.35 * fo * boil + 0.06 * st2
material(relief=0.075, tile_size=6, base=surface(albedo=mix(col, mix("#c8dad8", "#f0eee8", boil), fo), roughness=0.07 + 0.5 * fo, height=h))
