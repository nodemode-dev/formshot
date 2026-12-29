# Fern fiddleheads, 25 cm across: young fronds still rolled up like violin scrolls, bright green coils furred with copper scales
fur = 0.5          # copper scales
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein c leafy")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_c = 0
    q_leafy = 0
    for lay in range(2):
        s = 3071 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.62 + 0.4 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        sp = log(max(q, 0.03)) * 2.1 - th / 6.2832
                        g = sp - floor(sp)
                        c = 2 * g - 1
                        wid = 1 - smoothstep(abs(c), 0.86, 1.0)
                        e = 0.97 - q
                        tq = th * 9 - 4 * sp
                        frond = 0.5 + 0.5 * cos(6.2832 * tq)
                        zz = (0.42 * sqrt(max(1 - c * c, 0)) + 0.05 * frond * abs(c)) * (0.5 + 0.5 * smoothstep(q, 0, 0.5)) + 0.25 * (1 - q)
                        w = smoothstep(abs(c), 0.72, 0.95)
                        if u < 0 and v > 0.45 and v < 0.95:
                            e = e
                        if e > 0:
                            z = 0.1 + 0.12 * lay + 0.7 * 0.12 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_c = c
                                q_leafy = frond
    return best, me, ve, q_c, q_leafy
hr   = scratches(count=2600, length=(0.01, 0.035), width=0.0022, angle=0, angle_spread=360, curve=0.4, profile="round", seed=3085)
f    = foliage()
r, s = tile_random(f.id, seed=3091).value, tile_random(f.id, seed=3092).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3093)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3094)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#5f8f2c", "#93bb48", r), "#c3d67a", f.leafy * f.c.smoothstep(-0.2, 0.9) * 0.6)
col  = mix(col, "#2f4a1c", f.vein * 0.8) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.7)) * (0.72 + 0.5 * d.tone)
col  = mix(col, mix("#8a4f26", "#c98a4c", s), hr.smoothstep(0.2, 0.5) * fur)
base = surface(albedo=mix(mix("#1f1a12", "#3f331f", g), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.04 * hr * fur, on))
material(relief=0.085 * (0.5 + depth), tile_size=0.25, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
