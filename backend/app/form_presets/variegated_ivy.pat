# Variegated ivy, 40 cm across: five-lobed ivy leaves with cream borders and grey-green marbled hearts, trailing on thin red stems
cream = 0.5        # width of the cream border
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id vein rim")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    for lay in range(3):
        s = 1671 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 3.4 * (rnd(a, b, s + 3) - 0.5), 0.78 + 0.27 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u + 0.3, v)
                        th = atan2(v, u + 0.3)
                        at = abs(th)
                        far = 0.44 + 0.84 * max(1 - at / 0.5, 0) ** 1.2 + 0.55 * max(1 - abs(at - 0.95) / 0.45, 0) ** 1.2 + 0.36 * max(1 - abs(at - 1.9) / 0.5, 0)
                        far = far * (1 - 0.6 * smoothstep(at, 2.6, 3.14))
                        e = far - q
                        w = max(max(smoothstep(at, 0.07, 0.02), smoothstep(abs(at - 0.95), 0.06, 0.02)), 0.8 * smoothstep(abs(at - 1.9), 0.07, 0.02)) * smoothstep(q, 0.0, 0.1)
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz + 0.08 * (rnd(a, b, s + 8) - 0.5) * u - 0.05 * q
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
                                q_rim = e + 0.16 * noise(x, y, 0.22, 0.22, 1690) + 0.1 * rnd(a, b, s + 7)
    return best, me, ve, q_rim
f    = foliage()
r, s = tile_random(f.id, seed=1721).value, tile_random(f.id, seed=1722).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1723)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1724)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#d9d6a8", "#efeccb", s), mix(mix("#2c5a30", "#417443", r), "#8aa58a", fbm(freq=14, octaves=4, gain=0.6, seed=1721).smoothstep(0.52, 0.56) * 0.8), f.rim.smoothstep(0.06 + 0.22 * cream, 0.1 + 0.22 * cream))
col  = mix(col, "#c8d3a4", f.vein * 0.35) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#241f18", "#4a3b2e", g), col, on), roughness=mix(0.92, 0.3 + 0.14 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.035 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
