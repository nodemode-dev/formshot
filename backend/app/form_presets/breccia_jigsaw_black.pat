# Crackle breccia, 1 m across: black limestone burst into sharp pieces that would still fit together, healed with white calcite

burst = 0.45       # how far the pieces moved apart
a = worley(scale=5, bend=0.18, seed=351)
b = worley(scale=13, bend=0.15, seed=352)
c = worley(scale=31, bend=0.12, seed=353)
where = fbm(freq=3, octaves=4, gain=0.55, seed=354)
wide = 0.35 * burst + 0.02
ga = (wide * 0.8 * where.smoothstep(0.25, 0.7) - a.border).smoothstep(0, 0.012)
gb = (wide * 1.4 * where.smoothstep(0.38, 0.7) - b.border).smoothstep(0, 0.02)
gc = (wide * 2.0 * where.smoothstep(0.52, 0.72) - c.border).smoothstep(0, 0.03)
gap = max(ga, gb, gc)
own = tile_random(b.id, seed=355).value
d = fine_detail(size=0.02, specks=0.35, pits=0.06, seed=356)
hair = fractures(mode="network", scale=9, width=0.0016, wiggle=0.3, branches=0.7, rough=0.2, seed=357).depth
black = mix("#242527", "#43454a", 0.55 * own + 0.45 * tile_random(a.id, seed=358).value)
spar = mix("#d9d5cb", "#f0ede5", d.tint)
spar = mix(spar, "#b48b57", 0.5 * fbm(freq=12, octaves=5, seed=359).smoothstep(0.58, 0.72))
stone = mix(mix(black, "#b9b6ae", 0.6 * hair), spar, gap) * (0.62 + 0.76 * d.tone)
material(relief=0.0006, tile_size=1, base=surface(albedo=stone, roughness=0.12 + 0.12 * d.tone + 0.04 * gap, height=0.5 + 0.1 * d.height))
