# Salmon skin, 15 cm across: bright round silver scales shading to steel blue, black crosses and a lateral line
blue = 0.5         # blue of the back
@pixel(units=22, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(2):
        j = floor(y / 0.9167) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 22, j % 24
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 0.9167 - j) / 1.75
            w = 0.61 * sin(3.14159 * clamp(t, 0, 1)) ** 0.32
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.35 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.0 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 22 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 22, (v + 0.875) / 24
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1481).value
grow = 0.5 + 0.5 * sin((s.t + 0.25 * s.a * s.a) * 48)
@pixel(units=22, out="cross line")
def marks(x, y):
    best = 0
    for g in range(9):
        i, j = floor(x / 3.6667) + g % 3 - 1, floor(y / 3.6667) + floor(g / 3) - 1
        u, v = i % 6, j % 6
        dx, dy = x - (i + 0.2 + 0.6 * rnd(u, v, 1482)) * 3.6667, y - (j + 0.2 + 0.6 * rnd(u, v, 1483)) * 3.6667
        th = 6 * rnd(u, v, 1484)
        p, q = abs(dx * cos(th) + dy * sin(th)), abs(dy * cos(th) - dx * sin(th))
        e = min(max(p - 0.55, q - 0.17), max(q - 0.5, p - 0.17)) + 0.1 * noise(x, y, 0.4, 0.4, 1485)
        best = max(best, smoothstep(e, 0.05, -0.08) * (rnd(u, v, 1486) > 0.35) * (abs(x / 22 - 0.5) > 0.12))
    return best, smoothstep(abs(x - 11 - 0.15 * sin(6.2832 * y)), 0.16, 0.05)
m    = marks()
back = waves(shape="sine", freq=(1, 0), phase=0.0).smoothstep(0.2, 0.95)
silv = ramp(0.45 * r + 0.3 * grow + 0.3 * s.t, [(0.1, "#8f9aa3"), (0.5, "#c4ccd0"), (0.9, "#eceded")])
col  = mix(silv, silv * "#7f9ab0", back * blue)
col  = mix(mix(col, "#2c3036", m.cross * 0.9), "#6b7680", m.line * 0.6)
col  = mix("#6a747c", col, s.e.smoothstep(0, 0.1))
material(relief=0.01, tile_size=0.15, base=surface(albedo=col, roughness=0.16 + 0.14 * grow, metallic=0, height=s.height + 0.02 * grow))
