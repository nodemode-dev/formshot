# Fallen ginkgo leaves, 50 cm across: butter-yellow fans with a notch in the middle and fine ribs from the stalk, a few still green at the rim
green = 0.25       # leaves still green
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein rim")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    for lay in range(3):
        s = 1001 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.72 + 0.22 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.72
                        q = hypot(uu, v)
                        th = atan2(v, uu)
                        far = 1.48 + 0.05 * sin(th * 9 + 6 * rnd(a, b, s + 6)) + 0.03 * noise(x, y, 0.12, 0.12, 3) - 0.75 * smoothstep(abs(th), 0.16 + 0.1 * rnd(a, b, s + 7), 0)
                        e = min(far - q, (0.98 - abs(th)) * q * 1.3)
                        w = 0.8 * smoothstep(abs(sin(th * 26)), 0.4, 0.05) * smoothstep(q, 0.1, 0.5)
                        if uu < 0.25 and u > -1.02 and abs(v - 0.12 * uu * uu) < 0.035:
                            e, w, zz = 0.1, 1, 0.03
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz + 0.12 * (q - 0.6) * (rnd(a, b, s + 8) - 0.3) + 0.05 * sin(4 * th + 6 * rnd(a, b, s + 6))
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_rim = smoothstep(e, 0.3, 0)
    return best, me, ve, q_rim
f    = foliage()
r, s = tile_random(f.id, seed=1041).value, tile_random(f.id, seed=1042).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1043)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1044)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#c9992c"), (0.35, "#dfb83a"), (0.7, "#ecd160"), (1, "#b98a2f")]), "#8a9a3a", (green - s).smoothstep(-0.05, 0.05) * (0.4 + 0.6 * f.rim))
col  = mix(col, "#a77f25", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2a2219", "#4b3d2a", g), col, on), roughness=mix(0.92, 0.55 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.022 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
