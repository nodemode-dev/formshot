# Reticulated python skin, 30 cm across: a net of black zigzags edged in yellow, tan diamonds inside, silver flanks, smooth glossy scales
gloss = 0.6        # polish of the scales
@pixel(units=34, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(3):
        j = floor(y / 0.8947) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 34, j % 38
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 0.8947 - j) / 2.1
            w = 0.51 * sin(3.14159 * clamp(t, 0, 1)) ** 0.55
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.45 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.0 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 34 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 34, (v + 1.05) / 38
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1211).value
@pixel(units=1, out="net halo core eye")
def pattern(x, y, u=s.u, v=s.v):
    a = abs(u - 0.5) * 2
    b = abs(v * 3 - floor(v * 3) - 0.5) * 2
    d = a * 1.25 + b * 0.85 + 0.1 * noise(u, v, 0.2, 0.12, 1212)
    side = smoothstep(a, 0.6, 0.75)
    eye = smoothstep(hypot((a - 0.86) * 2.2, (1 - b) * 0.85), 0.24, 0.16)
    return smoothstep(abs(d - 0.92), 0.15, 0.1), smoothstep(abs(d - 0.92), 0.27, 0.2), side, eye
p    = pattern()
col  = mix("#a47f4d", "#9d978a", p.core)
col  = mix(mix(col, "#d8b03f", p.halo), "#262220", p.net)
col  = mix(col, "#ebe6d6", p.eye) * (0.8 + 0.3 * r)
col  = mix("#3b3128", col, s.e.smoothstep(0, 0.09))
fine = fbm(freq=100, octaves=4, gain=0.8, seed=1213)
material(relief=0.014, tile_size=0.3, base=surface(albedo=col, roughness=0.55 - 0.35 * gloss * s.e.smoothstep(0, 0.2) + 0.08 * fine, height=s.height))
