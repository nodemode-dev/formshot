# Haircap moss, 12 cm across: a forest of tiny green stars seen from above, some still closed, red-stalked spore caps between
capsules = 0.4     # spore capsules
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=8, out="h id vein tip")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_tip = 0
    kr, tip = 0, 0
    for lay in range(3):
        s = 4001 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 32) % 8, (j + 32) % 8
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.8 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.8 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.62 + 0.42 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(4):
                            tt = th * (9) / 6.2832 + 0.44 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (9)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (9)
                            far = 1.0 - 0.19 * k
                            s1 = lu / far
                            ee = (0.085) * ((1.02 - s1) ** 0.6 * min(1, 6 * s1 + 0.3)) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.16 + 0.1 * k - 0.1 * s1 - 5 * lv * lv
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(abs(lv), 0.018, 0.004)
                                    kr, tip = k, s1
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 8 * b + 64 * lay, w
                                q_tip = tip
    return best, me, ve, q_tip
cap  = scatter(count=70, shape="pebble", size=0.02, scale=(0.6, 1), evenness=0.4, rough=0.2, seed=4015)
gone = (tile_random(cap.id, seed=4016).value - capsules).smoothstep(0.01, 0)
f    = foliage()
r    = tile_random(f.id, seed=4021).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4023)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4024)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#3f6424"), (0.5, "#5e8a30"), (1, "#8fae48")]), "#c3cc70", f.tip.smoothstep(0.7, 1) * 0.4)
col  = mix(col, "#31501c", f.vein * 0.35) * (0.3 + 0.75 * f.h.smoothstep(0.1, 0.85)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#17180e", "#33301c", g), col, on), roughness=mix(0.92, 0.6, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.075 * (0.5 + depth), tile_size=0.12, base=base, layers=[
    layer("capsules", surface(albedo=mix("#8a4a24", "#c98f4a", tile_random(cap.id, seed=4017).value) * (0.7 + 0.5 * d.tone), roughness=0.5, height=0.7 + 0.35 * cap.height), mask=cap.height.smoothstep(0.02, 0.1) * gone, height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
