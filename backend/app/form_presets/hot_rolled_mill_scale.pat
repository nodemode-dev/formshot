# Hot-rolled steel plate, 60 cm across: smooth blue-grey mill scale with roller streaks, cracked off in patches to dull red-brown iron
bared = 0.35       # scale lost to the weather
roll = aniso_noise(scale=(4, 90), octaves=5, gain=0.72, seed=134)
soft = fbm(freq=4, octaves=9, gain=0.68, seed=141)
f    = fractures(mode="network", scale=20, width=0.0022, wiggle=0.3, branches=0.6, detail=44, seed=148)
r    = tile_random(f.id, seed=155).value
k    = peel_off(density=0.7 * soft + 0.3 * r, amount=0.04 + 0.6 * bared, size=0.03, rough=0.5, seed=162)
run  = scratches(count=120, length=(0.1, 0.45), width=0.0012, angle_spread=8, seed=169)
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=176)
scale_ = mix(mix("#5a626c", "#7c8690", 0.6 * roll + 0.4 * r), "#6d6469", soft.smoothstep(0.5, 0.75) * 0.6)
rust = palette(colors=["#6d4431", "#855641", "#5a3a2c", "#94674a"], size=0.05, seed=183) * (0.6 + 0.8 * d.tone)
material(relief=0.003, tile_size=0.6, base=surface(albedo=mix(mix(mix(scale_, "#99a0a5", run * 0.6), "#463c38", f.depth * 0.6 * soft), rust, k.gone), metallic=0, roughness=mix(0.32 + 0.14 * roll + 0.1 * d.tone, 0.85, k.gone), height=0.7 + 0.08 * roll - 0.35 * k.gone - 0.12 * f.depth + 0.12 * d.height * k.gone))
