# Warty gourds, 50 cm across: a heap of autumn gourds, orange, cream and bottle green, striped and covered with bumps
warts = 0.6        # how warty they are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein stripe bump")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_stripe = 0
    q_bump = 0
    stp, bump = 0, 0
    for lay in range(2):
        s = 5881 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.55 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.55 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.62 + 0.3 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        rr = hypot(u * 1.0, v * 1.12) / 0.95
                        e = 1 - rr
                        vv = clamp(v * 1.12 / max(sqrt(max(0.9 - u * u, 0.01)), 0.05), -1, 1)
                        rb = asin(vv) * 3.2
                        g = abs(rb - round(rb))
                        stp = smoothstep(g + 0.1 * noise(x, y, 0.2, 0.2, 5895), 0.3, 0.2)
                        w = 0.0
                        wt = noise(x, y, 0.16, 0.16, 5896 + 3 * lay)
                        bump = smoothstep(wt, 0.22, 0.6) * (1 if rnd(a, b, s + 11) < 0.75 else 0)
                        zz = 0.8 * sqrt(max(1 - rr * rr, 0)) - 0.09 * smoothstep(g, 0.4, 0.5) + 0.13 * warts * bump
                        if hypot(u + 0.86, v) < 0.13:
                            w = 1
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_stripe = stp
                                q_bump = bump
    return best, me, ve, q_stripe, q_bump
f    = foliage()
r, s = tile_random(f.id, seed=5901).value, tile_random(f.id, seed=5902).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5903)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5904)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#d9782a"), (0.25, "#e0a53a"), (0.42, "#e6dcbc"), (0.62, "#35552f"), (0.8, "#8a9a48"), (0.92, "#c94f24")], interpolation="constant"), ramp(r, [(0, "#a84a1c"), (0.25, "#4f7030"), (0.42, "#6f8a4a"), (0.62, "#d8cf9a"), (0.8, "#e2c04a"), (0.92, "#e6b06a")], interpolation="constant"), f.stripe * (s.smoothstep(0.25, 0.35)))
col  = mix(col, "#8f7a4a", f.vein * 0.9) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#e6d3a0", f.bump * warts * 0.35)
base = surface(albedo=mix(mix("#2a2013", "#5a4526", g), col, on), roughness=mix(0.92, 0.34 + 0.14 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.18 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
