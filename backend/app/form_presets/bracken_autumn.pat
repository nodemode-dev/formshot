# Autumn bracken, 1 m across: broad triangular fronds cut three times over, turning from green through gold to fox-brown
rust = 0.55        # how far it has turned
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_far = 0
    for lay in range(3):
        s = 1421 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.0 + 0.14 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.25 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.78 * min(1, 7 * q) * (1.02 - q) ** 0.9
                        av = abs(v)
                        k = q ** 0.9 * 9 - 1.1 * av
                        g = (k - round(k)) / 9
                        along = av / max(wide, 0.05)
                        half = 0.062 * (1.05 - along) ** 0.7
                        j = av * 26 - 9 * abs(g)
                        g2 = abs(j - round(j))
                        e = min(half - abs(g) * 1.0, (0.4 - g2) * 0.05) * 14
                        if abs(g) < 0.006:
                            e, w = 0.08, 0.7
                        if av > wide:
                            e = 0
                        if av < 0.014:
                            e, w = 0.1, 1
                        zz = 0.05 * (0.5 - g2) - 0.1 * av
                        if e > 0:
                            z = 0.1 + 0.22 * lay + 0.7 * 0.22 * rnd(a, b, s + 9) + zz + 0.14 * (rnd(a, b, s + 8) - 0.4) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_far = abs(v)
    return best, me, ve, q_far
f    = foliage()
r    = tile_random(f.id, seed=1451).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1453)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1454)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp((rust * 1.1 - 0.45 + 0.75 * r + 0.35 * f.far + 0.2 * (g - 0.5)).clamp(), [(0, "#4d7430"), (0.25, "#8a9a3c"), (0.45, "#c49a3c"), (0.7, "#a3622a"), (1, "#6e4022")])
col  = mix(col, "#d3b174", f.vein * 0.5) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#20180f", "#42321f", g), col, on), roughness=mix(0.92, 0.7, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.075 * (0.5 + depth), tile_size=1.0, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
