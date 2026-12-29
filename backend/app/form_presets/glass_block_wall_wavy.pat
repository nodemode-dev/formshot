# Glass block wall, 80 cm across: thick hollow glass bricks with a rippled inside, pale green light, white grout and bright rounded rims
ripple = 0.6       # how wavy the glass is
grime = 0.3        # dirt in the joints
@pixel(units=4, out="edge id px py")
def lay(x, y):
    x, y = (x + 0.5) % 4, (y + 0.5) % 4
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    return -box(px, py, 0.475, 0.475, 0.07), 1 + i + 4 * j, px, py
w    = lay()
wave = warp(fbm(freq=11, octaves=2, gain=0.35, seed=901), amount=0.05, freq=5, octaves=2, seed=902)
own  = tile_random(w.id, seed=903).value
on   = w.edge.smoothstep(0, 0.012)
rim  = w.edge.smoothstep(0.13, 0.02)
body = w.edge.smoothstep(0.0, 0.10).pow(0.5)
glow = (0.55 * wave.levels(0.3, 0.7) + 0.35 * (0.5 - w.py) + 0.2 * own).clamp()
glass = ramp(glow, [(0, "#6f8f86"), (0.3, "#96b5aa"), (0.6, "#c0d6cc"), (1, "#edf2ea")])
glass = mix(glass, "#5f7f76", 0.5 * w.edge.smoothstep(0.17, 0.12) * w.edge.smoothstep(0.07, 0.11))
glass = mix(glass, "#dcebe2", 0.6 * w.edge.smoothstep(0.05, 0.02))
d    = fine_detail(size=0.02, specks=0.4, pits=0.4, seed=904)
lime = mix(mix("#c4c0b5", "#e2ded4", d.tint), "#847d70", grime * fbm(freq=6, octaves=8, seed=905).smoothstep(0.4, 0.7)) * (0.6 + 0.8 * d.tone)
material(relief=0.03, tile_size=0.8, base=surface(albedo=mix(lime, glass, on), roughness=mix(0.9, 0.07 + 0.08 * rim, on), height=mix(0.15 + 0.08 * d.height, 0.45 + 0.4 * body + 0.35 * ripple * wave * w.edge.smoothstep(0.1, 0.18), on)))
