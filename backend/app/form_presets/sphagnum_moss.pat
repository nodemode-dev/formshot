# Sphagnum bog moss, 15 cm across: waterlogged cushions of shaggy pom-pom heads, lime, straw and wine-red in patches
red = 0.4          # wine-red patches
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id vein far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_far = 0
    for lay in range(3):
        s = 4031 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.7 + 0.32 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        n9 = 11
                        for k in range(3):
                            tt = th * n9 / 6.2832 + 0.37 * k + rnd(a, b, s + 6)
                            ta = (tt - round(tt)) * 6.2832 / n9
                            lu, lv = q * cos(ta), q * sin(ta)
                            s1 = lu / (1.0 - 0.24 * k)
                            cr = abs(s1 * 11 - 4 * abs(lv) - round(s1 * 11 - 4 * abs(lv)))
                            ee = 0.1 * (1.05 - s1) ** 0.4 * (0.45 + 1.1 * (0.5 - cr)) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.4 * (1 - q * q) + 0.07 * k + 0.12 * (0.5 - cr) - 2 * lv * lv
                                if zk > zz or e <= 0:
                                    e, zz, w = ee, zk, smoothstep(cr, 0.3, 0.5)
                        if e > 0:
                            z = 0.1 + 0.14 * lay + 0.7 * 0.14 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
                                q_far = q
    return best, me, ve, q_far
f    = foliage()
r, s = tile_random(f.id, seed=4051).value, tile_random(f.id, seed=4052).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4053)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4054)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(ramp(r, [(0, "#8a9a3c"), (0.5, "#b3bd5c"), (1, "#d3d08a")]), mix("#8c2a36", "#c0574c", s), fbm(freq=3, octaves=4, gain=0.6, seed=4045).smoothstep(0.62 - 0.3 * red, 0.7 - 0.3 * red) * (0.55 + 0.45 * r)), "#e6e2b4", (1 - f.far).smoothstep(0.55, 0.95) * 0.45)
col  = mix(col, "#5a5a24", f.vein * 0.45) * (0.3 + 0.75 * f.h.smoothstep(0.1, 0.75)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f1a10", "#3d3a1c", g), col, on), roughness=mix(0.92, 0.42 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.09 * (0.5 + depth), tile_size=0.15, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
