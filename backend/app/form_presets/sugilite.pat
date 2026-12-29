# Sugilite, 10 cm across: grape purple stone grown in lumpy grains, paler hearts, black manganese running between in branching seams

manganese = 0.45   # black seams
a = worley(scale=10, bend=0.8, seed=3061)
b = worley(scale=30, bend=0.7, seed=3062)
flow = warp(fbm(freq=4, octaves=6, gain=0.58, mode="ridged", seed=3063), amount=0.05, freq=6, octaves=3, seed=3064)
own, two = tile_random(a.id, seed=3065).value, tile_random(b.id, seed=3066).value
d = fine_detail(size=0.02, specks=0.45, pits=0.06, seed=3067)
sugar = fbm(freq=30, octaves=6, gain=0.72, seed=3068)
heart = a.border.smoothstep(0.05, 0.45)
v = 0.25 * own + 0.25 * two + 0.35 * heart + 0.4 * (sugar - 0.3)
stone = ramp(v, [(0.1, "#3f1f55"), (0.32, "#6a2f86"), (0.52, "#9450a8"), (0.72, "#bb7fc6"), (0.95, "#dcb6dc")])
seam = (flow + 0.25 * (sugar - 0.5) + 0.25 * (0.12 - a.border).smoothstep(0, 0.12) - 1.03 + 0.42 * manganese).smoothstep(0, 0.06)
stone = mix(stone, mix("#1f1c22", "#3a3340", d.tint), 0.93 * seam) * (0.74 + 0.52 * d.tone)
material(relief=0.0004, tile_size=0.1, base=surface(albedo=stone, roughness=0.14 + 0.1 * d.tone + 0.12 * seam, height=0.5 + 0.06 * d.height))
