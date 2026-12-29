# Sea-urchin shell, 6 cm across: rows of round bosses of falling size, violet between chalk white, pores in double lines
violet = 0.6       # strength of the violet
@pixel(units=4, out="boss ring col_")
def shell(x, y):
    c = floor(x)
    a = x - c - 0.5
    best, rg = 0, 0
    for (cx, rad, step, ph) in ((-0.2, 0.17, 0.42, 0.0), (0.2, 0.17, 0.42, 0.5), (0.0, 0.055, 0.2, 0.0), (-0.41, 0.06, 0.2, 0.5), (0.41, 0.06, 0.2, 0.0)):
        n = round(4 / step)
        s = 4 / n
        v = y / s + ph
        d = hypot(a - cx, (v - floor(v) - 0.5) * s)
        z = 0
        if d < rad:
            z = sqrt(1 - (d / rad) ** 2) * (0.5 + 1.8 * rad)
            if d < rad * 0.38:
                z += 0.25 * sqrt(1 - (d / (rad * 0.38)) ** 2)
        best = max(best, z)
        rg = max(rg, smoothstep(abs(d - rad * 1.15), 0.03, 0.0))
    return best, rg, smoothstep(abs(a), 0.5, 0.3)
s    = shell()
pore = scatter(count=1600, size=0.0028, scale=(0.6, 1), evenness=0.8, softness=1, seed=1)
fine = fbm(freq=60, octaves=5, gain=0.75, seed=2)
soft = fbm(freq=5, octaves=5, gain=0.55, seed=3)
col  = mix(mix("#d9cfc4", "#8a5f94", violet * (0.45 + 0.4 * soft + 0.25 * s.ring)), "#efe8dd", s.boss.smoothstep(0.15, 0.6))
material(relief=0.028, tile_size=0.06, base=surface(albedo=mix(col, "#5c3f63", pore.height * (1 - s.boss.smoothstep(0, 0.1)) * 0.7) * (0.85 + 0.28 * fine), roughness=0.55 + 0.14 * fine, height=0.8 * s.boss + 0.05 * s.ring + 0.04 * fine - 0.08 * pore.height))
