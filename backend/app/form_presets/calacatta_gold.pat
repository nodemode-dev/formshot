# Calacatta marble, 2 m across: bold slate veins that break into islands, honey stain along each side
gold = 0.6         # honey colour beside the veins
flow = vec2(fbm(freq=2, octaves=7, gain=0.6, seed=1) - 0.5, fbm(freq=2, octaves=7, gain=0.6, seed=2) - 0.5)
line = warp(waves(shape="triangle", freq=(1, 2)), by=flow, amount=0.5)
vein = (1 - 9 * abs(line - 0.52)).clamp()
side = (1 - 3.2 * abs(line - 0.52)).clamp()
crack = warp(worley(scale=5, bend=0.7, seed=3).border, by=flow, amount=0.2)
web  = (0.05 - crack).smoothstep(0, 0.05) * side
cloud = fbm(freq=7, octaves=8, gain=0.66, seed=4)
d    = fine_detail(size=0.01, specks=0.3, pits=0.04, seed=5)
white = mix("#e3dfd6", "#f4f0e8", 0.5 * d.tone + 0.5 * cloud)
warm = mix(white, "#c79a55", side.pow(1.5) * cloud.smoothstep(0.35, 0.65) * gold * 0.75)
stone = mix(warm, "#5d5f63", max(vein.smoothstep(0.1, 0.9) * cloud.smoothstep(0.25, 0.55), web * 0.8) * 0.85)
material(relief=0.0006, tile_size=2.0, base=surface(albedo=stone, roughness=0.12 + 0.08 * d.tone + 0.05 * vein, height=0.5 + 0.1 * d.height))
