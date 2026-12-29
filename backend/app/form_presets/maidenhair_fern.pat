# Maidenhair fern, 35 cm across: thin fan-shaped leaflets like green confetti, hovering in tiers on wire-thin black stalks
light = 0.5        # how bright the green is
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=9, out="h id vein rim")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    for lay in range(3):
        s = 1471 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 36) % 9, (j + 36) % 9
                if rnd(a, b, s) < 0.6:
                    dx, dy = px - i - 0.5 - 0.8 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.8 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.58 + 0.26 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.75
                        q = hypot(uu, v)
                        th = atan2(v, uu)
                        far = 1.2 + 0.26 * sqrt(abs(sin(th * 3.2 + 3 * rnd(a, b, s + 6)))) - 0.12 * smoothstep(abs(sin(th * 2 + 3 * rnd(a, b, s + 7))), 0.25, 0)
                        e = min(far - q, (1.12 - abs(th)) * q, 1.42 - q)
                        if q < 0.3 and abs(v) < 0.045:
                            e = 0.05
                        w = 0.6 * smoothstep(abs(sin(th * 15)), 0.35, 0.05) * smoothstep(q, 0.3, 0.8)
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz + 0.04 * (rnd(a, b, s + 8) - 0.5) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 9 * b + 81 * lay, w
                                q_rim = smoothstep(e, 0.2, 0)
    return best, me, ve, q_rim
wire = max(scratches(count=90, length=(0.12, 0.35), width=0.0045, angle=90, angle_spread=130, curve=0.5, profile="round", rough=0, seed=1490), scratches(count=130, length=(0.05, 0.15), width=0.003, angle=0, angle_spread=160, curve=0.6, profile="round", rough=0, seed=1491))
f    = foliage()
r, s = tile_random(f.id, seed=1501).value, tile_random(f.id, seed=1502).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1503)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1504)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#4f8038", "#74a64a", r), mix("#8fbd55", "#bcd982", s), light)
col  = mix(col, "#567f36", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.7)) * (0.72 + 0.5 * d.tone)
on   = max(on, wire.smoothstep(0.3, 0.6))
col  = mix(col, "#2a1f1a", wire.smoothstep(0.3, 0.6) * (1 - f.h.smoothstep(0.38, 0.42)))
base = surface(albedo=mix(mix("#1b1f14", "#33331f", g), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.25 * wire * (1 - f.h.smoothstep(0.02, 0.1)), on))
material(relief=0.035 * (0.5 + depth), tile_size=0.35, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
