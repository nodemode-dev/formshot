# Mahogany obsidian, 20 cm across: glossy black glass with red-brown iron smears stretched and curled by the flow

iron = 0.5         # how much red-brown there is
flow = vec2(fbm(freq=2, octaves=4, gain=0.5, seed=491) - 0.5, fbm(freq=2, octaves=4, gain=0.5, seed=492) - 0.5)
smear = warp(aniso_noise(scale=(3, 9), octaves=6, gain=0.55, seed=493), by=flow, amount=0.45)
line = warp(aniso_noise(scale=(5, 60), octaves=4, gain=0.6, seed=494), by=flow, amount=0.45)
spots = fbm(freq=26, octaves=5, gain=0.65, seed=495)
d = fine_detail(size=0.015, specks=0.25, pits=0.02, seed=496)
on = (smear + 0.28 * line + 0.35 * spots - 0.99 + 0.34 * iron).smoothstep(0, 0.035)
deep = (smear + 0.28 * line - 0.72 + 0.3 * iron).smoothstep(0, 0.2)
red = mix(mix("#7e3a24", "#a85a35", deep), "#5c2a20", 0.6 * line) * (0.65 + 0.7 * d.tone)
black = mix("#1f1e1f", "#322f30", line) * (0.8 + 0.4 * d.tone)
material(relief=0.0004, tile_size=0.2, base=surface(albedo=mix(black, red, on), roughness=0.06 + 0.06 * d.tone + 0.04 * on, height=0.5 + 0.06 * d.height))
