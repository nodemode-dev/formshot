# Resin sea art, 60 cm across: poured epoxy waves rolling onto sand, white lacing on clear turquoise deepening to navy, glass-smooth top
lacing = 0.6       # white cells in the surf
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=2351) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=2352) - 0.5)
@pixel(units=1, out="t d k")
def surf(x, y):
    n = 2
    v = y * n + 0.16 * sin(x * 6.2832) + 0.22 * noise(x, y, 0.35, 0.35, 2353) + 0.07 * noise(x, y, 0.1, 0.1, 2354)
    j = floor(v)
    t = v - j
    w = v * 4 + 0.35 * noise(x, y, 0.3, 0.1, 2355)
    return t, w - floor(w), j % n
s    = surf()
w1   = warp(worley(scale=20, jitter=1, bend=0.1, seed=2356).border, by=flow, amount=0.12)
w2   = warp(worley(scale=44, jitter=1, bend=0.1, seed=2357).border, by=flow, amount=0.12)
sand = fine_detail(size=0.01, specks=0.6, pits=0.4, seed=2358)
soft = fbm(freq=5, octaves=5, seed=2359)
sea  = ramp(s.t, [(0, "#d8c29a"), (0.14, "#d4c4a0"), (0.18, "#a8d4c8"), (0.34, "#4fb8b8"), (0.6, "#1f7f9c"), (0.85, "#1f4a78"), (0.97, "#23385c"), (1, "#d8c29a")])
sea  = mix(sea, sea * (0.6 + 0.8 * sand.tone), (0.18 - s.t).smoothstep(0, 0.05))
web  = max((0.09 - w1).smoothstep(0, 0.06), 0.8 * (0.1 - w2).smoothstep(0, 0.08))
zone = (1 - (s.d - 0.1).abs().smoothstep(0, 0.6)) * s.t.smoothstep(0.17, 0.22) * (1 - s.t.smoothstep(0.75, 0.95))
edge_ = max((0.02 - abs(s.t - 0.18 - 0.02 * soft)).smoothstep(0, 0.015), 0.9 * (0.07 - s.d).smoothstep(0, 0.05) * s.t.smoothstep(0.17, 0.2) * (1 - s.t.smoothstep(0.7, 0.9)))
wh   = max(edge_, web * zone * (0.4 + lacing))
material(relief=.006, tile_size=0.6, base=surface(albedo=mix(sea, "#f0eee8", wh.clamp()), roughness=0.05 + 0.05 * soft + 0.3 * (0.16 - s.t).smoothstep(0, 0.03), height=0.5 + 0.25 * wh + 0.15 * soft + 0.1 * s.t.smoothstep(0.1, 0.25)))
