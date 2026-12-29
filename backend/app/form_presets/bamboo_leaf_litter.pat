# Bamboo grove floor, 50 cm across: slim papery leaves fallen criss-cross, straw and silver, with brown culm sheaths among them
green = 0.12       # share of green leaves
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein sheath")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_sheath = 0
    sh = 0
    for lay in range(8):
        s = 5571 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.85 + 0.3 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.3 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        sh = 1 if rnd(a, b, s + 10) < 0.1 else 0
                        wide = (0.11 + 0.17 * sh) * sin(3.1416 * clamp(q, 0, 1) ** (0.7 + 0.2 * sh)) ** 0.85
                        av = abs(v)
                        e = (wide - av) * 2
                        w = max(smoothstep(av, 0.012, 0.004), 0.35 * smoothstep(abs(sin(v * 150)), 0.45, 0.1))
                        zz = (0.5 * (rnd(a, b, s + 8) - 0.5)) * av + 0.1 * (rnd(a, b, s + 7) - 0.5) * u + 0.08 * sh * (1 - (av / 0.3) ** 2)
                        if e > 0:
                            z = 0.1 + 0.1 * lay + 0.7 * 0.1 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_sheath = sh
    return best, me, ve, q_sheath
f    = foliage()
r, s = tile_random(f.id, seed=5591).value, tile_random(f.id, seed=5592).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5593)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5594)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(ramp(r, [(0, "#a08a5c"), (0.35, "#c3ad7c"), (0.7, "#d9caa2"), (1, "#b3a68e")]), mix("#7a9444", "#a9b868", s), (green - tile_random(f.id, seed=5599).value).smoothstep(0, 0.01)), mix("#7a5a38", "#a37f52", s), f.sheath)
col  = mix(col, "#8a7850", f.vein * 0.45) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2a2117", "#4f3f2a", g), col, on), roughness=mix(0.92, 0.55 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.03 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
