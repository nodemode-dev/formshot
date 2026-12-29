# Mackerel sky, 1000 m across: rows of small rippled cloud flakes like fish scales, opening to blue in lanes
@pixel(units=1, out="ph a")
def rows(x, y):
    c, s = 0, 0
    b = 2.2 * noise(x, y, 0.25, 0.25, 21)
    for i, j, w, p in ((3, 17, 1, 0.1), (2, 18, 0.6, 0.5), (4, 16, 0.6, 0.8), (3, 15, 0.3, 0.3)):
        q = 6.28318 * (i * x + j * y + p) + b
        c += w * cos(q)
        s += w * sin(q)
    return atan2(s, c) / 6.28318 + 0.5, hypot(c, s)
cover = 0.55       # how closed the cloud is
s    = rows()
rib  = (1 - abs(s.ph * 2 - 1))
w    = worley(scale=30, bend=0.25, seed=22)
v    = warp(w.border, amount=0.012, freq=16, octaves=3, seed=23)
soft = fbm(freq=3, octaves=4, gain=0.5, seed=24)
fine = fbm(freq=26, octaves=6, gain=0.62, seed=25)
den  = 0.55 * rib * s.a.smoothstep(0, 0.6) + 0.75 * v.smoothstep(0, 0.4) + 0.9 * (soft - 0.5) + 0.35 * (fine - 0.5) - 0.85 + 0.6 * cover
cl   = den.smoothstep(0, 0.42)
sky  = ramp(soft, [(0.3, "#3a6fa8"), (0.7, "#6a9ec8")])
col  = mix(sky, mix("#c3ccd6", "#f0efec", (cl * 1.1 - 0.15 + 0.3 * (fine - 0.5)).clamp()), cl.smoothstep(0, 0.6))
material(relief=0.018, tile_size=1000, base=surface(albedo=col, roughness=0.92, height=cl * (0.5 + 0.3 * fine)))
