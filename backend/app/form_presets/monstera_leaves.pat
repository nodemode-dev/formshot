# Swiss cheese plant, 90 cm across: great glossy hearts cut to the rib in deep fingers, with rows of holes beside the midrib
light = 0.3        # young light-green leaves
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(2):
        s = 2621 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 1.8 * (rnd(a, b, s + 3) - 0.5), 0.95 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        th = atan2(v, u + 0.45)
                        q = hypot(u + 0.45, v)
                        at = abs(th)
                        far = (0.86 + 0.6 * max(cos(th), 0) ** 1.5 + 0.1 * at * 0.6) * (1 - 0.6 * smoothstep(at, 2.8, 3.14))
                        rel = q / far
                        k = (u + 0.62 - 0.38 * abs(v) + 0.2 * v * v) * 4.6 + 0.5 * (1 if v > 0 else 0)
                        g = abs(k - round(k))
                        slot = 0.17 * smoothstep(abs(v), 0.34, 0.75) + 0.05
                        e = far - q
                        if abs(v) > 0.3 and abs(k) < 6:
                            e = min(e, (0.5 - g) * 0.22 * 2 - slot * 0.35)
                            if abs(v) < 0.42:
                                e = e
                        hole = 1 - (hypot((abs(k - floor(k) - 0.5) - 0.5) * 0.5, abs(v) - 0.19) / 0.055)
                        hole = 1 - hypot((0.5 - g) * 0.22 * 1.6, (abs(v) - 0.19) * 0.7) / 0.05
                        if hole > 0 and q > 0.25 and u < 0.7:
                            e = -hole
                        w = max(smoothstep(abs(v), 0.03, 0.01), 0.7 * smoothstep(g, 0.1, 0.03))
                        zz = -0.22 * abs(v) * abs(v) + 0.06 * (0.5 - g) - 0.15 * u * u
                        if e > 0:
                            z = 0.1 + 0.36 * lay + 0.7 * 0.36 * rnd(a, b, s + 9) + zz + 0.08 * (rnd(a, b, s + 8) - 0.5) * v
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
    return best, me, ve
f    = foliage()
r, s = tile_random(f.id, seed=2651).value, tile_random(f.id, seed=2652).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2653)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2654)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#1f4a26"), (0.6, "#2f6630"), (1, "#478038")]), "#7fae48", (light - s).smoothstep(0, 0.02))
col  = mix(col, "#9fbf74", f.vein * 0.45) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#161c12", "#2a2f1c", g), col, on), roughness=mix(0.92, 0.2 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.09 * (0.5 + depth), tile_size=0.9, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
