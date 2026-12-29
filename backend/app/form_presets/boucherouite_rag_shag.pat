# Boucherouite rag rug, 90 cm across: shaggy moroccan rug knotted from torn clothes, wild patches of pink, turquoise, orange, black and white strips
messy = 0.8        # strips lying every way
p    = pile(count=34, kind="cut", lean=0.7, angle=255, stray=messy, clump=0.4, splay=0.35, fibres=5, twist=0.25, uneven=0.9, seed=361)
tone = ["#d64f7f", "#2f9aa0", "#e8843a", "#e9e2d4", "#c23b3b", "#f0c24f", "#5b4b8a", "#8fbf6a", "#eeb7c4"]
@pixel(units=90, out="color")
def patches(x, y):
    a, b = x + 9 * noise(x, y, 24, 24, 362), y + 9 * noise(x, y, 24, 24, 363)
    d, who = cells(a, b, 15, 364)
    c = tone[floor(who * 8.99)]
    if d < 1.6:
        c = "#3a383d"
    if abs(sin(0.7 * b + 9 * who)) < 0.35 and who > 0.5:
        c = tone[floor(who * 77) % 9]
    return c
c    = patches()
r, s = tile_random(p.id, seed=365).value, tile_random(p.id, seed=366).value
odd  = ramp(s, [(0, "#d64f7f"), (0.3, "#e9e2d4"), (0.5, "#3aa0a4"), (0.7, "#e58b35"), (1, "#6a4c93")])
fuzz = fbm(freq=150, octaves=4, gain=1.0, seed=367)
rag  = mix(c, odd, (0.16 - r).smoothstep(0, 0.02)) * (0.75 + 0.35 * r + 0.15 * fuzz)
material(relief=0.04, tile_size=0.9, base=surface(albedo=rag * (0.42 + 0.75 * p.tone) * (1 - 0.3 * p.gap), roughness=0.92, height=p.height))
