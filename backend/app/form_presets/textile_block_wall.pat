# Textile block wall, 1.6 m across: cast blocks with a stepped square-in-square geometry and pierced corner slots, 1920s Californian house, warm sand concrete
grime = 0.45       # weather and streaks
worn = 0.35        # crumbled edges
@pixel(units=4, out="up id hole")
def lay(x, y):
    x, y = (x + 0.5) % 4, (y + 0.5) % 4
    i, j = floor(x), floor(y)
    px, py = x - i, y - j
    if i % 2 == 1:
        px = 1 - px
    if j % 2 == 1:
        py = 1 - py
    n = 0.012 * fbm(x, y, 0.1, 0.1, 3) * worn
    px, py = px + n, py + n
    e = min(min(px, 1 - px), min(py, 1 - py))
    h = 0.55
    a = max(px, py)
    h = h + 0.18 * smoothstep(0.86 - a, 0, 0.012) - 0.22 * smoothstep(0.70 - a, 0, 0.012) + 0.30 * smoothstep(0.56 - a, 0, 0.012) - 0.34 * smoothstep(0.38 - a, 0, 0.012) + 0.4 * smoothstep(0.2 - a, 0, 0.012)
    k = 0
    for q in range(3):
        c = 0.60 + 0.13 * q
        k = max(k, smoothstep(-box(px - 0.93, py - c + 0.3, 0.035, 0.045, 0), 0, 0.01), smoothstep(-box(px - c + 0.3, py - 0.93, 0.045, 0.035, 0), 0, 0.01))
    h = mix(h, -0.35, k)
    return h * smoothstep(e, 0.0, 0.012), 1 + i + 4 * j, k
w    = lay()
d    = fine_detail(size=0.025, specks=0.4, pits=0.4, seed=931)
soft = fbm(freq=4, octaves=9, gain=0.66, seed=932)
wall = mix("#a8967a", "#c4b394", soft.levels(0.3, 0.7)) * (0.55 + 0.9 * d.tone)
wall = wall * (0.88 + 0.24 * tile_random(w.id, seed=934).value)
hh   = w.up
age  = weather(hh, amount=grime, run_length=0.15, seed=935)
wall = mix(wall, wall * mix("#ffffff", "#6f6a60", 0.85), max(age.grime * 0.8, 0.8 * age.runs))
wall = mix(wall, "#2f2a24", 0.85 * w.hole)
material(relief=0.045, tile_size=1.6, base=surface(albedo=wall, roughness=0.93, height=hh + 0.05 * d.height))
