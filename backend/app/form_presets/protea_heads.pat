# King protea, 40 cm across: crowns of silky pink bracts round a white woolly dome of packed florets
pink = 0.55        # from cream to deep pink
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=2, out="h id vein tip dome far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_tip = 0
    q_dome = 0
    q_far = 0
    kr, tip = 0, 0
    dm = 0
    for lay in range(1):
        s = 3501 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 8) % 2, (j + 8) % 2
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.35 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.35 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.98 + 0.16 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(5):
                            tt = th * (13) / 6.2832 + 0.5 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (13)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (13)
                            far = 1.0 - 0.09 * k
                            s1 = lu / far
                            ee = (0.15) * (sin(3.1416 * clamp(0.25 + 0.72 * s1, 0, 1) ** 1.6) ** 0.7) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.12 + 0.07 * k + 0.55 * s1 * (1 - 0.3 * s1) - 3 * lv * lv
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(ee, 0.02, 0.0)
                                    kr, tip = k, s1
                        dm = 0
                        if q < 0.5:
                            f1 = q * 30
                            k3 = abs(sin(th * 17 + 3 * q)) * 0.5 + abs(sin(q * 38 - 2 * th)) * 0.5
                            e, w, dm = 0.2, 0, 1
                            zz = 0.42 + 0.42 * sqrt(1 - q * q * 4) + 0.07 * k3 * smoothstep(q, 0.02, 0.2)
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 2 * b + 4 * lay, w
                                q_tip = tip
                                q_dome = dm
                                q_far = q
    return best, me, ve, q_tip, q_dome, q_far
silk = scratches(count=2200, length=(0.01, 0.04), width=0.0018, angle=0, angle_spread=360, seed=3515)
f    = foliage()
r    = tile_random(f.id, seed=3521).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3523)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3524)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp((pink + 0.5 * (f.tip - 0.5) + 0.25 * (r - 0.5)).clamp(), [(0, "#e3d3a8"), (0.4, "#dca2a0"), (0.75, "#c9607c"), (1, "#9f3a5c")]), mix(mix("#cfc4b4", "#eee8dc", d.tone), "#b0616e", f.far.smoothstep(0.38, 0.5) * 0.5), f.dome)
col  = mix(col, "#f0dfe0", f.vein * 0.55) * (0.35 + 0.7 * f.h.smoothstep(0.1, 1.05)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#ece2d8", silk * 0.35)
base = surface(albedo=mix(mix("#24331c", "#4a6636", g), col, on), roughness=mix(0.92, 0.68, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.012 * silk, on))
material(relief=0.13 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
