# Diamond slates, 1.4 m across: square slates hung by one corner, pre-weathered zinc, lichen and rain marks
lichen = 0.3       # lichen cover
vary  = 0.6        # how much one tile differs from the next
@pixel(units=6, out="height id lip")
def lay(x, y):
    p, q = x + y, x - y
    i, j = floor(p), floor(q)
    a, b = p - i, q - j
    e = min(min(a, 1 - a), min(b, 1 - b))
    return 0.15 + 0.32 * (a + 1 - b) + 0.1 * smoothstep(e, 0.0, 0.03), 1 + (i + j + 24) % 12 + 12 * ((i - j + 24) % 12), smoothstep(min(1 - a, b), 0.07, 0.0)
s    = lay()
r, q = tile_random(s.id, seed=2).value, tile_random(s.id, seed=3).value
d    = fine_detail(id=s.id, size=0.03, specks=0.4, pits=0.3, seed=4)
soft = fbm(freq=6, octaves=8, gain=0.67, seed=5)
grow = colonies(size=0.03, amount=0.02 + 0.25 * lichen, form="rosette", lobes=0.7, porosity=0.3, seed=6)
body = ramp(r, [(0.0, "#7d8488"), (0.33, "#8d9498"), (0.67, "#6d7478"), (1.0, "#9da4a8")]) * (0.55 + 0.9 * d.tone) * (1 + vary * 0.35 * (q - 0.5))
body = mix(mix(body, "#2b2723", soft.smoothstep(0.5, 0.8) * 0.4), "#a9ab86", grow.mask * 0.7)
material(relief=0.014, tile_size=1.4, base=surface(albedo=mix("#1f1b18", mix(body, "#9da4a8", s.lip * 0.35), s.height.smoothstep(0, 0.1)), roughness=0.5 + 0.12 * d.tone, height=s.height + 0.03 * d.height))
