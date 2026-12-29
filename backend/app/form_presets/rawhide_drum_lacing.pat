# Rawhide drum lacing, 30 cm across: stretched translucent hide tied down by zigzag thongs over a dark wooden shell
tight = 0.6        # tension wrinkles in the skin
@pixel(units=1, out="skin thong rim id hole")
def drum(x, y):
    a = abs(y - 0.5)
    n = 6
    u = x * n
    f = abs(u - floor(u) - 0.5) * 2
    lip = 0.3 + 0.018 * cos(6.2832 * u) + 0.006 * noise(x, y, 0.08, 0.08, 2931)
    s = 0.5 - a
    skin = smoothstep(s, lip, lip - 0.012)
    t = (y - 0.2) / 0.6
    best, who = 0, 0
    for k in range(2):
        c = u - 0.5 * t
        if k == 1:
            c = u + 0.5 * t
        d = (c - round(c)) / n
        w = 0.0125
        z = sqrt(max(1 - (d / w) ** 2, 0)) * (y > 0.2) * (y < 0.8) * (1 - 0.12 * k)
        if z > best:
            best, who = z, 1 + round(c) % n + n * k
    hole = 0
    hx = u - round(u)
    hole = max(hole, smoothstep(hypot(hx / n, y - 0.2), 0.02, 0.014))
    hx = u + 0.5 - round(u + 0.5)
    hole = max(hole, smoothstep(hypot(hx / n, y - 0.8), 0.02, 0.014))
    rim = smoothstep(abs(s - 0.115), 0.022, 0.012)
    return skin, best, rim, who, hole
d    = drum()
vein = fractures(mode="network", scale=4, width=0.004, width_var=0.8, wiggle=1, branches=1, reach=0.2, rough=0.05, seed=2941).depth.blur(0.002)
wrin = warp(aniso_noise(scale=(48, 5), octaves=3, gain=0.6, seed=2942), amount=0.03, freq=4, seed=2943)
soft = fbm(freq=4, octaves=6, gain=0.58, seed=2944)
fine = fbm(freq=90, octaves=4, gain=0.8, seed=2945)
wood = aniso_noise(scale=(6, 110), octaves=4, gain=0.7, seed=2946)
raw  = mix("#c49a62", "#ecd9ae", 0.55 * soft + 0.35 * fine)
raw  = mix(raw, "#8a5a30", (0.6 * vein + 0.35 * d.rim).clamp())
shell = mix("#3f2618", "#7a4a2c", 0.6 * wood + 0.3 * soft)
thon = mix("#a87f4e", "#e2c896", 0.5 * fine + 0.4 * d.thong)
on   = d.thong.smoothstep(0.05, 0.3)
col  = mix(mix(mix(shell, raw, d.skin), "#2b1a10", d.hole * 0.9), thon, on)
h    = 0.15 * (1 - d.skin) * wood + d.skin * (0.32 + 0.16 * tight * wrin + 0.18 * d.rim + 0.05 * soft) - 0.15 * d.hole
material(relief=0.045, tile_size=0.3, base=surface(albedo=col, roughness=0.42 + 0.15 * fine + 0.2 * (1 - d.skin), height=max(h, on * (0.42 + 0.35 * d.thong))))
