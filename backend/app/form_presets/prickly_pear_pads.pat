# Prickly pear, 70 cm across: flat oval pads growing out of one another, dotted with tufts of spines, ruby fruits on the rims
spiny = 0.6        # length of the spines
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein fruit edge")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_fruit = 0
    q_edge = 0
    tf = 0
    for lay in range(2):
        s = 5911 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 0.75:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = -1.5708 + 2.2 * (rnd(a, b, s + 3) - 0.5), 0.72 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wd = 0.66 * sin(3.1416 * clamp(q, 0, 1) ** 1.35) ** 0.6
                        e = wd - abs(v)
                        gx, gy = u * 3.3, v * 3.3
                        jj = floor(gy * 1.15)
                        gx = gx + 0.5 * (abs(jj) % 2)
                        ax, ay = gx - floor(gx) - 0.5, (gy * 1.15 - jj - 0.5) / 1.15
                        ar = hypot(ax, ay)
                        nid = floor(gx) + 20 + 40 * (jj + 20)
                        t5 = atan2(ay, ax) * 5 / 6.2832 + rnd(nid, a, 5915)
                        sp = smoothstep(abs(t5 - round(t5)) * 1.2566 * ar, 0.045 * (1.1 - ar * 1.6), 0.012) * smoothstep(ar, 0.62 * spiny + 0.1, 0.5 * spiny)
                        w = max(smoothstep(ar, 0.09, 0.06), sp) * smoothstep(e, 0.02, 0.08)
                        zz = 0.36 * smoothstep(e, 0, 0.2) ** 0.5 + 0.12 * w
                        tf = 0
                        f3 = abs(v) * 3.4 + 0.5
                        if u > 0.35:
                            for k in range(3):
                                cx, cy = 0.93 - 0.17 * k * k * 0.5, 0.27 * k * (1 if rnd(a, b, s + 12) < 0.5 else -1)
                                rf = hypot((u - cx) / 0.2, (v - cy) / 0.115)
                                if rf < 1 and rnd(a + 5 * k, b, s + 13) < 0.6:
                                    e, tf, w = 0.2, 1, smoothstep(abs(sin(u * 40)) * abs(sin(v * 40)), 0.75, 0.95)
                                    zz = 0.4 + 0.2 * sqrt(1 - rf * rf)
                        if e > 0:
                            z = 0.1 + 0.42 * lay + 0.7 * 0.42 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_fruit = tf
                                q_edge = smoothstep(e, 0.12, 0)
    return best, me, ve, q_fruit, q_edge
f    = foliage()
r, s = tile_random(f.id, seed=5931).value, tile_random(f.id, seed=5932).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5933)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5934)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(ramp(r, [(0, "#4f7a48"), (0.6, "#6f9a5c"), (1, "#9ab87a")]), "#a9b9a0", d.tint * 0.35), mix("#8f1f3a", "#c43a4a", s), f.fruit) * (1 - 0.55 * f.edge * (1 - f.fruit))
col  = mix(col, "#e3d3a0", f.vein * 0.85) * (0.3 + 0.75 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#4a3c28", "#8f7a55", g), col, on), roughness=mix(0.92, 0.5 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.14 * (0.5 + depth), tile_size=0.7, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
