# Coral snake skin, 12 cm across: red, yellow and black rings over glassy smooth scales with black tips
tips = 0.6         # black tips on the red scales
@pixel(units=15, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(2):
        j = floor(y / 0.9375) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 15, j % 16
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 0.9375 - j) / 2.0
            w = 0.53 * sin(3.14159 * clamp(t, 0, 1)) ** 0.42
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.3 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.0 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 15 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 15, (v + 1.0) / 16
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1271).value
@pixel(units=1, out="red yellow")
def rings_(x, y, v=s.v):
    f = v + 0.68
    f = f - floor(f)
    return (f < 0.44) * 1.0, ((f > 0.44) * (f < 0.56) + (f > 0.88)) * 1.0
p    = rings_()
col  = mix(mix("#28272b", "#c22a1e", p.red), "#efcf3e", p.yellow)
col  = mix(col, "#28272b", s.t.smoothstep(0.72, 0.92) * tips * max(p.red, 0.5 * p.yellow))
fine = fbm(freq=70, octaves=5, gain=0.7, seed=1272)
col  = mix("#1f1d20", col * (0.85 + 0.2 * r), s.e.smoothstep(0, 0.07))
material(relief=0.016, tile_size=0.12, base=surface(albedo=col, roughness=0.13 + 0.12 * fine, height=s.height))
