# Cherry laurel hedge, 80 cm across: long shining apple-green leaves held upright and overlapping, pale midribs, a yellow leaf here and there
yellow = 0.06      # share of yellow leaves
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 1271 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 2.2 * (rnd(a, b, s + 3) - 0.5) + 3.1416 * 0, 0.98 + 0.17 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.2 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.36 * sin(3.1416 * clamp(q, 0, 1) ** 1.15) ** 0.62
                        e = (wide - abs(v))
                        k = q * 10 - abs(v) * 9
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.25 * lay + 0.7 * 0.25 * rnd(a, b, s + 9) + zz + -0.3 * abs(v) * rnd(a, b, s + 7) + 0.12 * (rnd(a, b, s + 8) - 0.4) * u - 0.06 * u * u
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
    return best, me, ve
f    = foliage()
r, s = tile_random(f.id, seed=1301).value, tile_random(f.id, seed=1302).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1303)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1304)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#2f5f22"), (0.45, "#4a812b"), (0.85, "#6ea03a"), (1, "#93b957")]), "#c9ab35", (yellow - s).smoothstep(0, 0.01))
col  = mix(col, "#c8dc95", f.vein * 0.3) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.17 + 0.13 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.075 * (0.5 + depth), tile_size=0.8, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
