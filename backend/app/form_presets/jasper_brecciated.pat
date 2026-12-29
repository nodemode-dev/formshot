# Brecciated jasper, 15 cm across: poppy red jasper smashed to splinters and glued with clear grey and black chalcedony, steel specks along the breaks

broken_ = 0.55     # how much of it is broken
k = aggregate(size=0.2, smallest=0.01, amount=0.5 + 0.45 * broken_, large=0.5, proud=0, angular=1, rough=0.25, seed=2221)
own, two = tile_random(k.id, seed=2222).value, tile_random(k.id, seed=2223).value
d = fine_detail(size=0.02, specks=0.3, pits=0.05, seed=2224)
cloud = fbm(freq=6, octaves=7, gain=0.6, seed=2225)
band = 0.5 + 0.5 * sin(6.2832 * 9 * (warp(gradient(freq=(1, 1)), amount=0.05, freq=4, seed=2226) + own))
hair = fractures(mode="network", scale=12, width=0.0018, wiggle=0.3, branches=0.8, rough=0.2, seed=2227).depth
red = ramp(own, ["#7e1f1a", "#a8321f", "#c4492b", "#8f2a30", "#b8693f"]) * (0.8 + 0.25 * band * (two > 0.6) + 0.25 * cloud)
glass = mix(mix("#34343a", "#8d8f94", cloud.smoothstep(0.35, 0.65)), "#c9c8c4", 0.4 * d.tint)
stone = mix(glass, red, k.stone)
stone = mix(stone, "#e0d3c4", 0.7 * hair * k.stone) * (0.74 + 0.52 * d.tone)
steel = (1 - k.stone) * (fbm(freq=50, octaves=4, gain=0.8, seed=2228) - 0.62).smoothstep(0, 0.02)
stone = mix(stone, "#a7a9ac", steel)
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.09 + 0.08 * d.tone + 0.15 * steel, height=0.5 + 0.06 * d.height, metallic=steel))
