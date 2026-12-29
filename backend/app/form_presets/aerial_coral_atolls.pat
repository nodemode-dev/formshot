# Coral atolls, 1000 m across: broken rings of reef and palm-green islets round pale lagoons in deep blue ocean
@pixel(units=3, out="lag dep reef land far")
def isle(x, y):
    lag, dep, reef, land, far = 0, 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 3, gy % 3
            dx = x - gx - 0.5 - 0.6 * (rnd(a, b, 95) - 0.5)
            dy = y - gy - 0.5 - 0.6 * (rnd(a, b, 96) - 0.5)
            q, w = rnd(a, b, 97), rnd(a, b, 98)
            t = 0.0 + 6.283 * (rnd(a, b, 99) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 3
            s = 0.2 + 0.24 * q
            e = hypot(u, v * (1.1 + 0.6 * w)) + 0.1 * noise(x, y, 0.5, 0.5, 91) + 0.03 * fbm(x, y, 0.15, 0.15, 92)
            d = e - s
            ln = smoothstep(d, 0.0, -0.05)
            if ln > lag:
                lag, dep = ln, smoothstep(d, -0.03, -0.75 * s)
            reef = max(reef, smoothstep(abs(d - 0.012), 0.055, 0.02))
            br = smoothstep(noise(u / (r + 0.01) * 0.6 + 2 * a, v / (r + 0.01) * 0.6 + 2 * b, 0.4, 0.4, 93), 0.0, 0.25)
            land = max(land, br * smoothstep(abs(d + 0.004 + 0.01 * noise(x, y, 0.1, 0.1, 94)), 0.022, 0.012))
            far = max(far, smoothstep(d, 0.2, 0.02))
    return lag, dep, reef, land, far
clear = 0.55       # brightness of the lagoons
t    = isle()
soft = fbm(freq=6, octaves=8, gain=0.66, seed=101)
fz   = fbm(freq=50, octaves=6, gain=0.75, seed=102)
bom  = colonies(density=t.lag * (1 - t.reef), size=0.012, levels=3, amount=0.35, seed=103).mask
swl  = warp(waves(shape="sine", freq=(11, 17)), amount=0.04, freq=4, octaves=3, seed=104)
sea  = mix(ramp(soft, [(0.3, "#1f3a5f"), (0.7, "#27507a")]), "#2f7f98", t.far * 0.7)
lag_ = ramp(t.dep + 0.3 * (soft - 0.5), [(0, "#a9e0cf"), (0.45, "#62c2c0"), (1, "#2f8fa6")]) * (0.7 + 0.5 * clear)
lag_ = mix(lag_, "#5a8a78", bom * 0.6)
col  = mix(mix(sea, lag_, t.lag), "#b9a98a", t.reef * (0.45 + 0.5 * fz))
surf = (t.reef * t.far * (1 - t.lag) * 1.4 + fz - 1.15).smoothstep(0, 0.3)
col  = mix(mix(col, "#eceeea", surf), "#e6d9b8", t.land.smoothstep(0.05, 0.3))
palm = (t.land + 0.35 * (fz - 0.5)).smoothstep(0.62, 0.72)
col  = mix(col, mix("#3f6034", "#6d8a48", fz), palm)
material(relief=0.004, tile_size=1000, base=surface(albedo=col, roughness=mix(0.12, 0.85, max(t.land, surf)), height=0.2 + 0.05 * swl * (1 - t.lag) + 0.2 * t.reef + 0.35 * t.land + 0.3 * palm * fz))
