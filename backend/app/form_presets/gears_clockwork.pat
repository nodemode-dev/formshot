# Clockwork, 15 cm across: brass wheels in layers, spokes, pinions and steel screws over a dark plate
polish_ = 0.6      # brightness of the brass
@pixel(units=4, out="height id kind")
def wheels(x, y):
    best, me, kd = 0.08, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 4) % 4, (j + 4) % 4
            cx, cy = i + 0.5 + 0.5 * (rnd(u, v, 1) - 0.5), j + 0.5 + 0.5 * (rnd(u, v, 2) - 0.5)
            rad = 0.34 + 0.55 * rnd(u, v, 3)
            dx, dy = x - cx, y - cy
            r, a = hypot(dx, dy), atan2(dy, dx) / 6.2832 + rnd(u, v, 4)
            nt = round(rad * 46)
            f = a * nt - floor(a * nt)
            tooth = smoothstep(abs(f - 0.5), 0.34, 0.2)
            out_ = rad - 0.045 + 0.045 * tooth - r
            sp = 4 + floor(rnd(u, v, 5) * 3)
            g = abs(a * sp - floor(a * sp) - 0.5) * 6.2832 * r / sp
            solid = max(max(0.16 * rad / 0.6 - r, r - rad * 0.74), 0.035 - g)
            e = min(out_, solid)
            lv = 0.15 + 0.6 * rnd(u, v, 6)
            if e > 0:
                h = lv + 0.1 * smoothstep(e, 0, 0.012) + 0.03 * smoothstep(abs(r - rad * 0.85), 0.02, 0.0)
                if h > best:
                    best, me, kd = h, 1 + u + 4 * v, 0
            if r < 0.075 and lv + 0.2 > best:
                best, me, kd = lv + 0.2 - 0.08 * smoothstep(abs(dx * cos(a * 0 + 9 * lv) + dy * sin(9 * lv)), 0.014, 0.009), 50 + u + 4 * v, 1
    return best, me, kd
w    = wheels()
r    = tile_random(w.id, seed=1).value
turn = fbm(freq=100, octaves=3, gain=0.9, seed=2)
soft = fbm(freq=6, octaves=7, gain=0.65, seed=3)
on   = w.height.smoothstep(0.09, 0.14)
brass = ramp(r, [(0, "#c79a48"), (0.4, "#dfb964"), (0.7, "#c98a56"), (1, "#e8cf92")]) * (0.95 + 0.08 * turn)
col  = mix("#5a4a38", mix(brass, "#c2c6cc", w.kind), on)
material(relief=0.045, tile_size=0.15, base=surface(albedo=col, metallic=on.threshold(0.5), roughness=mix(0.7, 0.42 - 0.24 * polish_ + 0.12 * turn + 0.2 * soft.smoothstep(0.5, 0.75), on), height=w.height))
