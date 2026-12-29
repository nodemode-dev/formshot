# Croton, 50 cm across: stiff strap leaves splashed yellow, orange, red and bottle-green along the veins, no two marked the same
fire = 0.5         # more red and orange
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein spot")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_spot = 0
    for lay in range(4):
        s = 2571 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.02 + 0.13 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.3 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.27 * sin(3.1416 * clamp(q, 0, 1) ** 0.85) ** 0.5
                        e = wide - abs(v)
                        k = q * 11 - 5 * abs(v)
                        g = abs(k - round(k))
                        w = max(smoothstep(abs(v), 0.035, 0.012), smoothstep(g, 0.2 + 0.12 * noise(x, y, 0.4, 0.4, 2590), 0.05) * smoothstep(abs(v) / wide, 1.05, 0.7))
                        zz = -0.3 * abs(v) + 0.1 * u * (rnd(a, b, s + 8) - 0.4) * 2 + 0.05 * sin(9 * u + 6 * rnd(a, b, s + 7))
                        if q > 0.995 or q < 0.01:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_spot = smoothstep(noise(x, y, 0.16, 0.16, 2592), 0.12, 0.3)
    return best, me, ve, q_spot
f    = foliage()
r, s = tile_random(f.id, seed=2601).value, tile_random(f.id, seed=2602).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2603)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2604)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#24452a", mix("#a83226", "#6c1f28", s), (r + fire - 0.75).smoothstep(-0.1, 0.1)), mix("#e2a92c", "#d9652a", (s + 0.7 * fire - 0.5).clamp()), f.spot * 0.9)
col  = mix(col, "#ecc24a", f.vein * 0.85) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.24 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.055 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
