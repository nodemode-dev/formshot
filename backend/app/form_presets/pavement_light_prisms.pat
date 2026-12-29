# Pavement lights, 1 m across: round lenses of thick purple-tinged glass cast into an iron frame, old cellar window in the footway, some cracked
worn = 0.5         # scratches on the glass
grime = 0.4        # dirt between the lenses
@pixel(units=8, out="e id fr")
def lay(x, y):
    x, y = (x + 2.356) % 8, (y + 2.356) % 8
    i, j = floor(x / 4), floor(y / 4)
    px, py = x - 4 * i, y - 4 * j
    ed = min(min(px, 4 - px), min(py, 4 - py))
    if ed < 0.22:
        return 0, 500 + i + 2 * j, smoothstep(ed, 0.03, 0.05) * 1
    u, v = (px - 0.22) / 0.7120, (py - 0.22) / 0.7120
    a, b = floor(u), floor(v)
    r = hypot(u - a - 0.5, v - b - 0.5)
    return 0.41 - r, 1 + a + 5 * b + 25 * (i + 2 * j), 0
w    = lay()
own  = tile_random(w.id, seed=2031).value
o2   = tile_random(w.id, seed=2032).value
soft = fbm(freq=5, octaves=9, gain=0.68, seed=2033)
fg   = fbm(freq=80, octaves=6, gain=0.85, seed=2034)
on   = w.e.smoothstep(0, 0.02)
deep = w.e.smoothstep(0, 0.34)
scr  = scratches(count=900, length=(0.01, 0.05), width=0.0012, angle_spread=180, seed=2036)
crk  = fractures(mode="network", scale=22, width=0.0025, branches=0.3, seed=2037).depth * (o2 > 0.78).clamp()
glass = ramp((0.55 * own + 0.45 * deep).clamp(), [(0, "#4b4358"), (0.35, "#7d6f8c"), (0.65, "#a79bb0"), (0.85, "#a9c0b8"), (1, "#d5dcd6")]) * (0.75 + 0.35 * deep)
glass = mix(mix(glass, "#dcdad8", worn * 0.6 * scr), "#2f2a33", 0.7 * crk)
iron = mix("#46484a" * (0.7 + 0.6 * fg), "#7e553a", (soft + 0.3 * fg - 0.65).smoothstep(0, 0.12) * 0.8)
iron = mix(iron, "#5d5344", grime * soft.smoothstep(0.4, 0.7))
wall = mix(iron, glass, on)
wall = mix(wall, "#8c8d8c", 0.4 * w.fr)
material(relief=0.016, tile_size=1, base=surface(albedo=wall, roughness=mix(0.75, 0.10 + 0.35 * worn * (0.4 * soft + scr) , on), height=mix(0.45 + 0.06 * fg + 0.25 * w.fr, 0.55 + 0.25 * deep - 0.05 * scr - 0.2 * crk, on)))
