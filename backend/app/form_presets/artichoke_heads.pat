# Globe artichokes, 30 cm across: fleshy green bracts lapped like armour, notched and purple at the tips, head pressed against head
purple = 0.5       # purple tinge
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=2, out="h id vein tip edge")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_tip = 0
    q_edge = 0
    kr, tip = 0, 0
    for lay in range(1):
        s = 3531 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 8) % 2, (j + 8) % 2
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.35 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.35 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.95 + 0.16 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(6):
                            tt = th * (7) / 6.2832 + 0.5 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (7)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (7)
                            far = 1.02 * sqrt(1 - 0.158 * k)
                            s1 = lu / far
                            ee = (0.37 * (1 - 0.1 * k)) * (sin(3.1416 * clamp(0.1 + 0.8 * s1, 0, 1)) ** 0.45 * (1 - 0.28 * smoothstep(s1, 0.75, 1.0)) - 0.25 * smoothstep(s1, 0.93, 1.0) * smoothstep(abs(lv), 0.06, 0)) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.62 * sqrt(max(1 - 0.9 * q * q, 0)) + 0.11 * k + 0.34 * smoothstep(s1, 0.4, 1) - 3 * lv * lv
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(abs(lv), 0.02, 0.005) * 0.5 + 0.5 * smoothstep(ee, 0.025, 0)
                                    kr, tip = k, s1
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 2 * b + 4 * lay, w
                                q_tip = tip
                                q_edge = smoothstep(e, 0.05, 0.0)
    return best, me, ve, q_tip, q_edge
f    = foliage()
r, s = tile_random(f.id, seed=3551).value, tile_random(f.id, seed=3552).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3553)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3554)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#5d7a42", "#93a868", 0.5 * r + 0.5 * f.tip), "#6f4468", (f.tip.smoothstep(0.72, 1.0) * purple * (1.1 + 0.9 * s) + 0.5 * (purple - 0.5) * r).clamp()) * (0.42 + 0.75 * f.tip.smoothstep(0.45, 0.95)) * (1 + 0.45 * f.edge)
col  = mix(col, "#c3cd9a", f.vein * 0.4) * (0.35 + 0.7 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1c2414", "#344226", g), col, on), roughness=mix(0.92, 0.52 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.2 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
