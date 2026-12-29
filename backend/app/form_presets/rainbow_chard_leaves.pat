# Rainbow chard, 50 cm across: savoyed dark leaves on shocking red, yellow, orange and white stalks whose colour runs into every vein
crinkle = 0.6      # how crinkled the leaves are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein stem")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_stem = 0
    for lay in range(3):
        s = 2761 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 2.4 * (rnd(a, b, s + 3) - 0.5), 1.0 + 0.15 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.52 * sin(3.1416 * clamp(q, 0, 1) ** 0.95) ** 0.7 + 0.035 * sin(q * 34 + 6 * rnd(a, b, s + 6)) * smoothstep(q, 0.05, 0.3)
                        e = wide - abs(v)
                        if q > 0.995 or q < 0.01:
                            e = 0
                        k = q * 7 - 3.4 * abs(v) + 0.5 * (1 if v > 0 else 0)
                        g = abs(k - round(k))
                        rw = 0.085 * (1.15 - q)
                        w = max(smoothstep(abs(v), rw, rw * 0.55), 0.85 * smoothstep(g, 0.1 * (1.3 - abs(v) / max(wide, 0.05)), 0.03))
                        puff = abs(noise(x, y, 0.2, 0.2, 2770)) + 0.5 * abs(noise(x, y, 0.1, 0.1, 2771))
                        zz = 0.14 * smoothstep(abs(v), rw, 0) - 0.15 * abs(v) + 0.16 * crinkle * (1 - puff * 1.6) * (1 - w)
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_stem = smoothstep(abs(v), rw * 1.05, rw * 0.7)
    return best, me, ve, q_stem
f    = foliage()
r, s = tile_random(f.id, seed=2781).value, tile_random(f.id, seed=2782).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2783)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2784)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#254a26"), (0.5, "#386a2e"), (1, "#5a8a38")])
col  = mix(col, "#c2cf98", f.vein * 0.0) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
dye  = ramp(s, [(0, "#b81f3c"), (0.32, "#d8357a"), (0.5, "#e2a322"), (0.7, "#d8622a"), (0.86, "#e6e2cc")], interpolation="constant")
col  = mix(col, dye * (0.75 + 0.3 * d.tone), (0.6 * f.vein + 0.6 * f.stem).clamp())
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.3 + 0.14 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.06 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
