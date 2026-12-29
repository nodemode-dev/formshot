# Chicken wire anhydrite, 30 cm across: white lumps pressed together until only a thin dark net of mud is left between them

net = 0.45         # thickness of the dark net
a = worley(scale=8, bend=0.7, seed=611)
b = worley(scale=20, bend=0.6, seed=612)
where = fbm(freq=3, octaves=4, seed=613).smoothstep(0.45, 0.6)
wide = 0.02 + 0.13 * net
wa = (wide * (0.6 + 0.8 * fbm(freq=14, octaves=4, seed=614)) - a.border).smoothstep(0, 0.03)
wb = (wide * 1.2 - b.border).smoothstep(0, 0.05) * where
mud = max(wa, wb)
puff = mix(a.border.smoothstep(0, 0.4), b.border.smoothstep(0, 0.4), where)
crys = fbm(freq=50, octaves=5, gain=0.75, seed=615)
own = tile_random(a.id, seed=616).value
d = fine_detail(size=0.02, specks=0.4, pits=0.06, seed=617)
white = mix(mix("#cfd2d3", "#efeeea", own), "#b7bdc2", 0.6 * (1 - puff)) * (0.8 + 0.4 * crys)
stone = mix(white, mix("#3b3733", "#6a6058", d.tint), mud * 0.92) * (0.66 + 0.68 * d.tone)
material(relief=0.012, tile_size=0.3, base=surface(albedo=stone, roughness=0.42 + 0.2 * d.tone + 0.2 * mud, height=0.35 + 0.4 * puff + 0.06 * crys + 0.06 * d.height - 0.1 * mud))
