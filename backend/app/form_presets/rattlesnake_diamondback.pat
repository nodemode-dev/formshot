# Diamondback rattlesnake skin, 20 cm across: dusty brown diamonds outlined in cream, every scale with a sharp keel
dust = 0.5         # desert dust
@pixel(units=24, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(3):
        j = floor(y / 0.9231) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 24, j % 26
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 0.9231 - j) / 2.3
            w = 0.475 * sin(3.14159 * clamp(t, 0, 1)) ** 0.75
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.45 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.32 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 24 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 24, (v + 1.15) / 26
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1231).value
@pixel(units=1, out="line dark inner")
def pattern(x, y, u=s.u, v=s.v):
    a, b = abs(u - 0.5) * 2, abs(v * 2 - floor(v * 2) - 0.5) * 2
    d = a * 1.15 + b * 0.95
    return smoothstep(abs(d - 0.93), 0.09, 0.06), smoothstep(d, 0.85, 0.8), smoothstep(d, 0.5, 0.42)
p    = pattern()
col  = mix("#a38d6f", "#5b4836", p.dark)
col  = mix(mix(col, "#94795a", p.inner), "#e6d9ba", p.line) * (0.72 + 0.45 * r)
fine = fbm(freq=90, octaves=5, gain=0.85, seed=1232)
col  = mix(col, "#cbb48f", (fine - 0.35).clamp() * dust)
col  = mix("#33291f", col, s.e.smoothstep(0, 0.1))
material(relief=0.026, tile_size=0.2, base=surface(albedo=col, roughness=0.78 + 0.1 * fine, height=s.height + 0.03 * fine))
