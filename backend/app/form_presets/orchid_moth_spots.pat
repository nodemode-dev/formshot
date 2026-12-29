# Spotted moth orchids, 35 cm across: broad white petals freckled and veined with magenta, a yellow lip in the middle of every flower
spots = 0.6        # how heavily freckled
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein lip fade edge")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_lip = 0
    q_fade = 0
    q_edge = 0
    lp = 0
    for lay in range(2):
        s = 3591 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 0.55:
                    dx, dy = px - i - 0.5 - 0.55 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.55 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 1.6 * (rnd(a, b, s + 3) - 0.5), 0.8 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        k = round(th / 1.2566)
                        ta = th - 1.2566 * k
                        lu, lv = q * cos(ta), q * sin(ta)
                        bg = 1 if abs(k) == 1 else 0
                        wd = 0.58 if bg > 0 else 0.33
                        s1 = lu / (1.0 if bg > 0 else 0.93)
                        e = wd * sin(3.1416 * clamp(0.06 + 0.92 * s1, 0, 1) ** (0.95 if bg > 0 else 0.85)) ** 0.62 - abs(lv)
                        if s1 > 1 or s1 < 0:
                            e = 0
                        w = smoothstep(abs(sin(lv * 24 / (0.35 + lu))), 0.22, 0.04) * smoothstep(s1, 0.95, 0.4)
                        zz = 0.12 * bg + 0.16 * s1 * (1 - s1) - 0.25 * lv * lv
                        lp = 0
                        rl = hypot((u + 0.13) / 0.2, v / 0.24)
                        if rl < 1:
                            e, w, lp, zz = 0.2, 0, 1 + smoothstep(rl, 0.4, 0.5), 0.3 + 0.1 * sqrt(1 - rl * rl) - 0.1 * smoothstep(abs(v), 0.03, 0.0)
                        if hypot(u - 0.02, v) < 0.09:
                            e, lp, zz = 0.2, 3, 0.46
                        if e > 0:
                            z = 0.1 + 0.34 * lay + 0.7 * 0.34 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_lip = lp
                                q_fade = smoothstep(q, 1.0, 0.25)
                                q_edge = smoothstep(e, 0.09, 0)
    return best, me, ve, q_lip, q_fade, q_edge
dots = scatter(count=2600, shape="disc", size=0.0085, scale=(0.35, 1), evenness=0.5, outline="natural", rough=0.4, seed=3605)
f    = foliage()
r, s = tile_random(f.id, seed=3611).value, tile_random(f.id, seed=3612).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3613)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3614)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#e2dbe0", "#f0ecec", d.tone), "#b03a86", (dots.height.smoothstep(0.1, 0.35) * (f.fade * 1.3 + spots - 0.95 + 0.5 * (r - 0.5)).smoothstep(0, 0.35)).clamp() * 0.9) * mix(1, "#d690bd", (0.75 * f.fade + 0.5 * s).clamp()) * (1 - 0.35 * f.edge)
col  = mix(col, "#c25a9c", f.vein * 0.4) * (0.6 + 0.45 * f.h.smoothstep(0.1, 0.75)) * (0.72 + 0.5 * d.tone)
lipc = mix(mix("#d9a52a", "#a01f5a", (f.lip - 1).clamp()), "#efe2ea", (f.lip - 2).clamp())
col  = mix(col, lipc * (0.8 + 0.3 * d.tone), f.lip.clamp())
base = surface(albedo=mix(mix("#1f3018", "#46683a", g), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.08 * (0.5 + depth), tile_size=0.35, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
