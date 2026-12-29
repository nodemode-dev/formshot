# Nerve plant, 12 cm across: little oval leaves covered by a bright network of white or pink veins as if drawn with a fine pen
pink = 0.5         # share of pink-veined leaves
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein body")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_body = 0
    for lay in range(3):
        s = 2661 + 20 * lay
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
                        q = (u + 1) / 2
                        wide = 0.66 * sin(3.1416 * clamp(q, 0, 1) ** 0.9) ** 0.62
                        e = wide - abs(v)
                        k = q * 5.5 - 3.2 * abs(v) + 0.25 * (1 if v > 0 else 0) + 0.1 * noise(x, y, 0.3, 0.3, 2670)
                        g = abs(k - round(k))
                        w = max(smoothstep(abs(v), 0.045, 0.015), smoothstep(g, 0.13, 0.04) * smoothstep(e, 0.03, 0.12))
                        zz = -0.12 * abs(v) + 0.1 * g - 0.18 * u * u
                        if q > 0.995 or q < 0.01:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_body = smoothstep(e, 0.05, 0.12)
    return best, me, ve, q_body
net  = worley(scale=26, bend=0.5, seed=2675)
mesh = (0.12 - net.border).smoothstep(0, 0.09)
f    = foliage()
r, s = tile_random(f.id, seed=2681).value, tile_random(f.id, seed=2682).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2683)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2684)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#2c5a30", "#4a7f3e", 0.6 * r + 0.4 * net.border.smoothstep(0, 0.5)), mix("#e6ebd8", "#e0607e", (pink - s).smoothstep(-0.02, 0.02)), max(mesh * f.body, f.vein * 0.95))
col  = mix(col, "#e9ddd2", f.vein * 0.15) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.42 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height - 0.03 * mesh * f.body, on))
material(relief=0.035 * (0.5 + depth), tile_size=0.12, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
