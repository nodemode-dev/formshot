# Cured tobacco leaves, 50 cm across: big wrinkled leaves hung and dried to gold, chestnut and dark brown, leathery and a little sticky
dark = 0.45        # how long they were cured
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(4):
        s = 2791 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.03 + 0.12 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.35 * (rnd(a, b, s + 6) - 0.5) * u * u + 0.03 * sin(5 * u + 6 * rnd(a, b, s + 7))
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.44 * sin(3.1416 * clamp(q, 0, 1) ** 0.95) ** 0.7
                        e = (wide - abs(v))
                        k = q * 9 - abs(v) * 6
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        zz = -0.12 * abs(v) + 0.1 * smoothstep(abs(v), 0.05, 0.0)
                        if e > 0:
                            z = 0.1 + 0.18 * lay + 0.7 * 0.18 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
    return best, me, ve
wr   = warp(worley(scale=22, bend=0.6, seed=2805).border, amount=0.02, freq=8, seed=2806).smoothstep(0, 0.4)
fold = warp(fbm(freq=9, octaves=4, gain=0.5, mode="ridged", seed=2807), amount=0.03, freq=5, seed=2808)
f    = foliage()
r    = tile_random(f.id, seed=2811).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2813)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2814)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp((0.55 * r + 0.75 * dark - 0.15 + 0.35 * (fbm(freq=6, octaves=5, seed=2809) - 0.5)).clamp(), [(0, "#c39a4c"), (0.35, "#a4703a"), (0.65, "#7c4a28"), (1, "#4e2e1f")]) * (0.8 + 0.25 * wr)
col  = mix(col, "#c9a56e", f.vein * 0.45) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2a1a12", "#4a2f1f", g), col, on), roughness=mix(0.92, 0.48 + 0.18 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.1 * wr + 0.12 * fold, on))
material(relief=0.028 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
