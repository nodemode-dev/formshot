# Precast window facade, 6 m across: 1960s office block of deep sculpted concrete frames, each one funnels in to a dark rounded window, exposed white stone
grime = 0.45       # black rain streaks below the ledges
lights = 0.2       # windows with a light on
@pixel(units=4, out="h1 id b")
def lay(x, y):
    x, y = (x + 0.5) % 4, (y + 0.6) % 4
    i, j = floor(x), floor(y / 1.3333)
    px, py = x - i - 0.5, (y / 1.3333 - j - 0.5) * 1.3333
    a = box(px, py, 0.47, 0.637, 0.02)
    b = box(px, py + 0.03, 0.25, 0.38, 0.09)
    t = clamp(-a / max(-a + b, 0.001), 0, 1)
    h = 1 - 0.75 * t ** 1.3
    if b < 0:
        h = 0.1
    return h * smoothstep(-a, 0.0, 0.008) + 0.1, 1 + i + 4 * j, b
w    = lay()
g    = aggregate(size=0.006, smallest=0.002, amount=0.9, large=0.5, proud=0.5, seed=1021)
d    = fine_detail(size=0.02, specks=0.6, pits=0.3, seed=1022)
own  = tile_random(w.id, seed=1023).value
stone = ramp(tile_random(g.id, seed=1024).value, [(0, "#8f887c"), (0.3, "#c0b8a9"), (0.8, "#dcd5c7"), (1, "#a79c8c")])
wall = mix("#b3ab9d", stone, 0.8 * g.stone) * (0.6 + 0.8 * d.tone) * (0.93 + 0.14 * own)
hh   = w.h1
age  = weather(hh, amount=grime, run_length=0.12, seed=1025)
wall = mix(wall, wall * mix("#ffffff", "#57534c", 0.85), max(age.grime * 0.8, 0.8 * age.runs))
pane = w.b.smoothstep(0.004, -0.004)
bar  = w.b.smoothstep(-0.03, -0.022) * pane
sky  = ramp(fbm(freq=3, octaves=5, seed=1027) + 0.3 * (own - 0.5), [(0.2, "#26323b"), (0.5, "#40525e"), (0.8, "#7f949e")])
lit  = (tile_random(w.id, seed=1028).value - 1 + lights).smoothstep(0, 0.02)
glass = mix(mix(sky, "#c9a868", 0.5 * lit), "#5c5f60", bar)
wall = mix(wall, glass, pane)
material(relief=0.06, tile_size=6, base=surface(albedo=wall, roughness=mix(0.92, 0.1 + 0.4 * bar, pane), height=hh + 0.02 * g.height * (1 - pane)))
