# Liesegang sandstone, 50 cm across: pale sandstone painted by iron water: thin rust hoops one inside the other, joint by joint

hoops = 11         # rust hoops in each block (5 to 18)
crack = fractures(mode="network", scale=3, width=0.003, wiggle=0.25, branches=0, rough=0.3, seed=731)
wob = 0.05 * (fbm(freq=5, octaves=5, gain=0.5, seed=732) - 0.5)
t = (crack.dist + wob) * 6 * hoops * 0.55
f = fract(t)
line = f.smoothstep(0.1, 0.75) * (1 - f.smoothstep(0.86, 0.98))
fade = fbm(freq=3, octaves=4, seed=733).smoothstep(0.25, 0.6)
own = tile_random(crack.id, seed=734).value
sand = fbm(freq=128, octaves=4, gain=0.9, seed=735)
d = fine_detail(size=0.012, specks=0.7, pits=0.3, seed=736)
base_ = mix("#dcc59c", "#cfa877", 0.6 * own + 0.4 * fbm(freq=4, octaves=5, seed=737))
stone = mix(base_, "#9a4a26", line * (0.35 + 0.6 * fade))
stone = mix(stone, "#5c2e1c", crack.depth.smoothstep(0.1, 0.6) * 0.8) * (0.42 + 0.7 * d.tone + 0.46 * sand)
material(relief=0.003, tile_size=0.5, base=surface(albedo=stone, roughness=0.9 + 0.06 * d.tone, height=0.5 + 0.12 * sand + 0.1 * d.height + 0.1 * line - 0.3 * crack.depth))
