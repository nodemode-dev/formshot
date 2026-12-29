# Pike flank, 25 cm across: rows of pale bean-shaped flecks on moss green, small scales each with a gold glint
gold = 0.6         # gold glints
@pixel(units=48, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(2):
        j = floor(y / 1.2) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 48, j % 40
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 1.2 - j) / 1.8
            w = 0.56 * sin(3.14159 * clamp(t, 0, 1)) ** 0.4
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.3 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.0 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 48 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 48, (v + 0.9) / 40
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1591).value
@pixel(units=1, out="bean belly")
def flecks(x, y, u=s.u, v=s.v):
    c = u * 9 + 0.3 * noise(u, v, 0.3, 0.3, 1592)
    i = floor(c) % 9
    k = v * 8 + 0.8 * rnd(i, 1, 1593)
    j = floor(k) % 8
    a, b = c - floor(c) - 0.5, k - floor(k) - 0.5
    w = 0.2 + 0.1 * rnd(i, j, 1594)
    e = hypot(a, max(abs(b) - 0.3 * rnd(i, j, 1595), 0) * 1.1)
    return smoothstep(e, w + 0.05, w - 0.05), smoothstep(abs(u - 0.5) * 2, 0.85, 0.98)
m    = flecks()
soft = fbm(freq=3, octaves=5, gain=0.55, seed=1596)
moss = mix("#3f4a26", "#7a7d3e", 0.6 * soft + 0.3 * r)
col  = mix(mix(moss, "#dcd9a4", m.bean * 0.9), "#ebe4c8", m.belly * 0.8)
glint = (0.3 - abs(s.a)).smoothstep(0, 0.2) * s.t.smoothstep(0.65, 0.85)
col  = mix(col * (0.65 + 0.4 * s.e.smoothstep(0, 0.2)), "#e6cf6a", glint * gold * r.smoothstep(0.3, 0.8))
material(relief=0.007, tile_size=0.25, base=surface(albedo=col, roughness=0.2 + 0.14 * (1 - r), height=s.height + 0.15 * soft))
