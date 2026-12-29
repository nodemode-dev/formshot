# Emerald tree boa skin, 20 cm across: vivid green scales with a broken white lightning line down the back, yellow belly edge
white = 0.6        # how much white
@pixel(units=26, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(2):
        j = floor(y / 0.7647) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 26, j % 34
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 0.7647 - j) / 2.0
            w = 0.5 * sin(3.14159 * clamp(t, 0, 1)) ** 0.65
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.4 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.06 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 26 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 26, (v + 1.0) / 34
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1291).value
@pixel(units=1, out="bolt belly")
def pattern(x, y, u=s.u, v=s.v, r=r):
    a = abs(u - 0.5) * 2
    f = abs(v * 5 - floor(v * 5) - 0.5) * 2
    w = 0.05 + 0.5 * white * max(f - 0.35, 0) ** 1.2
    return (a < w + 0.08 * (r - 0.5)) * 1.0, smoothstep(a + 0.08 * (r - 0.5), 0.84, 0.92)
p    = pattern()
fine = fbm(freq=60, octaves=5, gain=0.75, seed=1292)
green = ramp(0.5 * r + 0.3 * s.t + 0.2 * fine, [(0.1, "#1d6b2c"), (0.5, "#35a03c"), (0.9, "#7cc94a")])
col  = mix(mix(green, "#e4c93e", p.belly), "#eef0e2", p.bolt)
col  = mix("#154a24", col, s.e.smoothstep(0, 0.1))
material(relief=0.018, tile_size=0.2, base=surface(albedo=col, roughness=0.34 + 0.14 * fine, height=s.height))
