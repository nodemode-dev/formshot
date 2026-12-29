# Pine needle floor, 60 cm across: rust needles in pairs, lying every way over dark humus, bits of bark, green ones on top
green = 0.12       # share of fresh green needles
h1   = debris(size=0.09, smallest=0.03, wide=0.022, amount=1, small=0.7, split=0, chips=0.04, bend=0.5, torn=0.1, stray=1, seed=1)
h2   = debris(size=0.09, smallest=0.03, wide=0.022, amount=0.8, small=0.4, split=0, chips=0.02, bend=0.5, torn=0.1, stray=1, seed=2)
r, s = tile_random(h1.id, seed=3).value, tile_random(h2.id, seed=4).value
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, seed=5)
hue  = [(0, "#5a3a22"), (0.3, "#8a5c33"), (0.6, "#a87846"), (0.85, "#c29a63"), (1, "#6b4a30")]
soil = palette(colors=[(0, "#241a12"), (0.5, "#35281c"), (1, "#1a130d")], size=0.05, seed=6) * (0.5 + d.tone)
low  = ramp(r, hue) * (0.35 + 0.6 * h1.grain)
top  = mix(ramp(s, hue), "#6f8038", (green - tile_random(h2.id, seed=7).value).smoothstep(0, 0.01)) * (0.55 + 0.9 * h2.grain)
material(relief=0.014, tile_size=0.6, base=surface(albedo=soil, roughness=0.95, height=0.15 * d.height), layers=[
    layer("old needles", surface(albedo=low, roughness=0.8, height=0.15 + 0.35 * h1.height), mask=h1.cover, height=replace(level=0, scale=1), small=True),
    layer("new needles", surface(albedo=top, roughness=0.62, height=0.4 + 0.5 * h2.height), mask=h2.cover, height=replace(level=0, scale=1), small=True),
])
