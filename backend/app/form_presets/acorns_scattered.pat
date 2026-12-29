# Acorns, 20 cm across: glossy striped acorns, some still in their knobbly cups, some green, tumbled over each other
cupped = 0.6       # share still in the cup
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein cup knob along")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_cup = 0
    q_knob = 0
    q_along = 0
    cp, st = 0, 0
    for lay in range(3):
        s = 5711 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.72 + 0.16 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        av = abs(v)
                        w0 = 0.43 * sqrt(max(1 - ((u + 0.06) / 0.88) ** 2, 0))
                        e = w0 - av
                        cp, st = 0, 0
                        if u > 0.8 and av < 0.05:
                            e = max(e, 0.04)
                        z1 = sqrt(max(w0 * w0 - v * v, 0))
                        w = smoothstep(abs(sin(asin(clamp(v / max(w0, 0.01), -1, 1)) * 11)), 0.35, 0.05)
                        if rnd(a, b, s + 10) < cupped and u < -0.22 + 0.06 * v * v and u > -0.98:
                            w1 = 0.53 * sqrt(max(1 - ((u + 0.24) / 0.6) ** 2, 0.0))
                            e = w1 - av
                            cp = 1
                            sx, sy = u * 13, asin(clamp(v / max(w1, 0.01), -1, 1)) * 6 + 0.5 * (floor(u * 13) % 2)
                            st = hypot(sx - floor(sx) - 0.5, sy - floor(sy) - 0.5)
                            z1 = sqrt(max(w1 * w1 - v * v, 0)) + 0.045 * (0.6 - st)
                            w = 0
                        zz = 0.8 * z1
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_cup = cp
                                q_knob = st
                                q_along = q
    return best, me, ve, q_cup, q_knob, q_along
f    = foliage()
r    = tile_random(f.id, seed=5731).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5733)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5734)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(ramp(r, [(0, "#8f9a3c"), (0.18, "#a88a3a"), (0.3, "#a8692c"), (0.7, "#8a4a20"), (1, "#c28a48")]), "#d9b678", (0.3 - f.along).smoothstep(0, 0.15) * 0.7), mix("#a38d6a", "#5e4a34", f.knob.smoothstep(0.15, 0.6)), f.cup)
col  = mix(col, "#5a2f18", f.vein * 0.45) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#241b12", "#4a3823", g), col, on), roughness=mix(0.92, 0.24 + 0.6 * f.cup + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.1 * (0.5 + depth), tile_size=0.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
