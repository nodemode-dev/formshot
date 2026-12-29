# Chrysanthemum, 20 cm across: great shaggy blooms of long incurving petals, bronze outside and gold within, brushing against each other
bronze = 0.5       # bronze backs
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=2, out="h id vein tip ring")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_tip = 0
    q_ring = 0
    kr, tip = 0, 0
    for lay in range(1):
        s = 3471 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 8) % 2, (j + 8) % 2
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.4 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.4 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.0 + 0.14 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(9):
                            tt = th * (19) / 6.2832 + 0.43 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (19)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (19)
                            far = 1.0 - 0.1 * k
                            s1 = lu / far
                            ee = (0.082 * (1 - 0.04 * k)) * (sin(3.1416 * clamp(0.12 + 0.85 * s1, 0, 1) ** 1.2) ** 0.6) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.5 * sqrt(max(1 - q * q, 0)) + 0.055 * k + 0.24 * s1 * s1 - 22 * lv * lv * (0.5 + s1) + 0.1 * rnd(pn, k + 10 * a + 20 * b, 3480)
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(abs(sin(lv * 90)), 0.5, 0.1) * 0.6
                                    kr, tip = k, s1
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 2 * b + 4 * lay, w
                                q_tip = tip
                                q_ring = kr
    return best, me, ve, q_tip, q_ring
f    = foliage()
r, s = tile_random(f.id, seed=3491).value, tile_random(f.id, seed=3492).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3493)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3494)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#d99a2a", "#efc95a", 0.4 * s + 0.6 * f.tip), mix("#a8522a", "#c27a45", d.tint), ((1 - f.ring / 9) * f.tip * 1.4 * bronze + 0.3 * (r - 0.5)).clamp())
col  = mix(col, "#8a4a1c", f.vein * 0.4) * (0.35 + 0.7 * f.h.smoothstep(0.1, 1.1)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#243318", "#3f5a2c", g), col, on), roughness=mix(0.92, 0.55, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.13 * (0.5 + depth), tile_size=0.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
