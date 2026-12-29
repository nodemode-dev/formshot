# Chipped enamel, 50 cm across: thick white vitreous coat with blue-black ground at every chip, rust rings, hairline crazing
chips = 0.4        # number and size of chips
hit  = scatter(count=int(12 + 40 * chips), size=0.035, scale=(0.15, 1), profile="dome", softness=1, rough=1, evenness=0.2, seed=1)
r    = tile_random(hit.id, seed=2).value
torn = warp(hit.height, amount=0.016, freq=26, octaves=5, seed=6)
edge = torn.smoothstep(0.12, 0.18)
core = torn.smoothstep(0.35, 0.45)
star = fractures(mode="network", scale=24, width=0.0009, wiggle=0.2, branches=0.2, rough=0.1, seed=3).depth
near = edge.blur(0.025).auto_levels()
soft = fbm(freq=5, octaves=5, gain=0.55, seed=4)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=5)
white = mix("#dbdcd6", "#f2f1ea", 0.6 * soft + 0.4 * d.tone)
white = mix(mix(white, "#9a7a5a", star.smoothstep(0.3, 0.7) * near * 0.6), "#a9703f", (near - 0.25).clamp() * 0.5)
col  = mix(mix(white, mix("#1f2530", "#3a4250", d.tone), edge), mix("#5a2d1a", "#98552f", d.tone), core * (r - 0.35).smoothstep(0, 0.1))
material(relief=0.004, tile_size=0.5, base=surface(albedo=col, roughness=mix(0.1 + 0.06 * soft, 0.55 + 0.3 * core, edge), height=0.8 + 0.06 * soft - 0.35 * edge - 0.2 * core + 0.04 * d.height * edge))
