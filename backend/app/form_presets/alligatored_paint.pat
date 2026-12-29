# Alligatored paint, 25 cm across: thick old coats split like reptile hide, long blocks with cross cracks, older brown paint and bare wood in the gaps
gap  = 0.5         # width of the cracks
a    = worley(scale=16, stretch=2, along="y", bend=0.18, jitter=0.75, seed=677)
b    = worley(scale=40, bend=0.2, seed=684)
r, s = tile_random(a.id, seed=691).value, tile_random(a.id, seed=698).value
soft = fbm(freq=5, octaves=8, gain=0.67, seed=705)
wide = (0.05 + 0.14 * gap) * (0.6 + 0.8 * soft)
block = (a.border - wide * 0.5).smoothstep(0, 0.09)
hair = (0.05 - b.border).smoothstep(0, 0.05) * (soft + 0.4 * r - 0.7).smoothstep(0, 0.1)
d    = fine_detail(size=0.03, specks=0.3, pits=0.25, seed=712)
curl = (0.22 - a.border).smoothstep(0, 0.2) * block
paint = mix(mix("#b9b8a0", "#d8d5bf", 0.5 * r + 0.5 * d.tone), "#8f8a72", soft.smoothstep(0.55, 0.75) * 0.6)
under = mix("#5a3d2a", "#8a6a4c", d.tone)
on   = block.threshold(0.4)
material(relief=0.035, tile_size=0.25, base=surface(albedo=mix(under, mix(paint, "#5f5644", hair * 0.8), on), metallic=0, roughness=mix(0.9, 0.46 + 0.14 * d.tone + 0.15 * hair, on), height=0.7 * block + 0.16 * curl + 0.1 * s * on - 0.12 * hair + 0.04 * d.height))
