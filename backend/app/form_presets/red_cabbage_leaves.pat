# Red cabbage leaves, 30 cm across: smooth purple leaves with a powdery blue bloom and stout violet-white ribs, wrapped tight over each other
bloom = 0.5        # powdery blue bloom
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein rim")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    for lay in range(3):
        s = 2711 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.98 + 0.17 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        th = atan2(v, u + 0.8)
                        q = hypot(u + 0.8, v)
                        far = 1.62 + 0.05 * sin(7 * th + 6 * rnd(a, b, s + 6)) + 0.05 * noise(x, y, 0.3, 0.3, 2725)
                        e = min(far - q, (1.15 - abs(th)) * q)
                        k = th * 5.5 + 0.35 * sin(3 * q) * (1 if th > 0 else -1)
                        g = abs(k - round(k))
                        rad = 0.09 * (1.25 - q / far) + 0.01
                        w = smoothstep(g * q / 5.5 * 1.6, rad, rad * 0.4) * smoothstep(q, 0.02, 0.2)
                        k2 = q * 5 - 2.2 * g
                        w = max(w, 0.45 * smoothstep(abs(k2 - round(k2)), 0.09, 0.03) * smoothstep(g, 0.05, 0.12))
                        zz = 0.12 * w - 0.25 * v * v + 0.2 * smoothstep(q / far, 0.8, 1)
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_rim = smoothstep(e, 0.14, 0)
    return best, me, ve, q_rim
f    = foliage()
r    = tile_random(f.id, seed=2731).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2733)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2734)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#5a2350", "#7c3a72", 0.6 * r + 0.4 * d.tint), "#7f7fae", g.smoothstep(0.42, 0.65) * bloom * 0.8)
col  = mix(col, "#d9bfd6", f.vein * 0.75) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#3f1838", f.rim * 0.4)
base = surface(albedo=mix(mix("#2a1428", "#4a2446", g), col, on), roughness=mix(0.92, 0.42 + 0.18 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.06 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
