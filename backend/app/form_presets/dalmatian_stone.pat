# Dalmatian stone, 12 cm across: cream stone sprinkled with black blots of every size, some with a rusty rim

blots = 0.55       # how many black blots
rust = 0.4         # rusty rims
w = worley(scale=15, bend=0.75, seed=721)
v = worley(scale=38, bend=0.7, seed=722)
s1 = (blots * 0.8 - tile_random(w.id, seed=723).value).smoothstep(0, 0.02) * (0.36 * tile_random(w.id, seed=724).value + 0.12 - w.f1)
s2 = (blots * 0.7 - tile_random(v.id, seed=725).value).smoothstep(0, 0.02) * (0.34 * tile_random(v.id, seed=726).value + 0.06 - v.f1)
blot = max(s1.smoothstep(0, 0.02), s2.smoothstep(0, 0.04))
halo = s1.blur(0.006).smoothstep(-0.0, 0.03) * (1 - blot)
cloud = fbm(freq=5, octaves=7, gain=0.6, seed=727)
d = fine_detail(size=0.015, specks=0.35, pits=0.05, seed=728)
cream = mix("#d9cbb2", "#efe6d5", cloud)
cream = mix(cream, "#c08a52", 0.35 * cloud.smoothstep(0.58, 0.72))
stone = mix(cream, "#b5763d", (halo * rust * 1.6).clamp())
stone = mix(stone, mix("#1f1e1e", "#3a3633", d.tint), blot * 0.95) * (0.68 + 0.64 * d.tone)
material(relief=0.0004, tile_size=0.12, base=surface(albedo=stone, roughness=0.09 + 0.08 * d.tone, height=0.5 + 0.08 * d.height))
