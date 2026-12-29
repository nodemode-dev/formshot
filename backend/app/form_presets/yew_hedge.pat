# Yew hedge, 30 cm across: dark flat needles ranked on both sides of every twig, thick as fur, soft lime tips where it has grown since the clipping
fresh = 0.45       # lime-green new growth
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id vein tip")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_tip = 0
    for lay in range(4):
        s = 1321 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.88 + 0.22 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.34 * min(1, 6 * q) * min(1, 3.2 * (1.02 - q)) + 0.02
                        k = q * 15 - 1.6 * abs(v) + 0.5 * (1 if v > 0 else 0)
                        g = abs(k - round(k))
                        e = 0.1 + min(0.34 - g, (wide - abs(v)) * 6) - 0.1
                        if abs(v) < 0.022:
                            e, w = 0.05, 1
                        zz = 0.05 * (0.4 - g) - 0.12 * abs(v)
                        if e > 0:
                            z = 0.1 + 0.17 * lay + 0.7 * 0.17 * rnd(a, b, s + 9) + zz + 0.12 * (rnd(a, b, s + 8) - 0.3) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
                                q_tip = q
    return best, me, ve, q_tip
f    = foliage()
r, s = tile_random(f.id, seed=1351).value, tile_random(f.id, seed=1352).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1353)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1354)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#1f3a1e"), (0.6, "#2f5228"), (1, "#456b30")]), mix("#7f9f3e", "#a9bd58", d.tint), (f.tip.smoothstep(0.35, 0.95) * (fresh + 0.4 * (s - 0.5))).clamp())
col  = mix(col, "#7a7a3e", f.vein * 0.6) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1a1c12", "#2f2a1a", g), col, on), roughness=mix(0.92, 0.42 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.035 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
