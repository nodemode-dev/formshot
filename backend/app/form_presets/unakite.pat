# Unakite, 10 cm across: pistachio green and salmon pink crystals in clumps with grey quartz between

pinks = 0.5        # pink against green
g = worley(scale=30, bend=0.75, seed=1171)
big = fbm(freq=6, octaves=4, gain=0.55, seed=1172)
own, two = tile_random(g.id, seed=1173).value, tile_random(g.id, seed=1174).value
v = big + 0.34 * (own - 0.5)
cut = 0.36 + 0.28 * pinks
fine = worley(scale=90, bend=0.6, seed=1175)
f = tile_random(fine.id, seed=1176).value
d = fine_detail(size=0.02, specks=0.45, pits=0.08, seed=1177)
cleave = 0.5 + 0.5 * sin(260 * (gradient(freq=(1, 2)) * two + gradient(freq=(2, -1)) * (1 - two)))
pink = mix("#c97c68", "#e8b39c", 0.7 * two + 0.3 * cleave)
green = mix("#54702f", "#a3b463", 0.6 * f + 0.4 * two)
quartz = mix("#9d9f9b", "#c6c6bf", f)
stone = mix(pink, green, v > cut)
stone = mix(stone, quartz, (two > 0.88) * 1.0)
stone = mix(stone, "#38442a", (0.05 - g.border).smoothstep(0, 0.05) * 0.5 * (v > cut)) * (0.62 + 0.76 * d.tone)
material(relief=0.0006, tile_size=0.1, base=surface(albedo=stone, roughness=0.12 + 0.12 * d.tone, height=0.5 + 0.1 * d.height + 0.02 * own))
