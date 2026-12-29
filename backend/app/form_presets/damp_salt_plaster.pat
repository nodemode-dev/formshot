# Damp wall with salt, 1.6 m across: rising damp in old plaster, brown tide lines one above the other, white salt fur, blisters and crumbling patches
damp = 0.5         # how wet the wall is
salt = 0.6         # white salt crust
f    = warp(fbm(freq=3, octaves=6, gain=0.55, seed=1281), amount=0.05, freq=6, octaves=5, seed=1282)
wet  = (f - 0.70 + 0.4 * damp)
t1   = (0.012 - abs(wet - 0.0)).smoothstep(-0.006, 0.004)
t2   = (0.010 - abs(wet - 0.045)).smoothstep(-0.004, 0.010)
t3   = (0.012 - abs(wet - 0.10)).smoothstep(-0.004, 0.012)
in1  = wet.smoothstep(-0.02, 0.02)
fur  = colonies(density=(0.10 - abs(wet - 0.05)).smoothstep(0, 0.08), size=0.03, amount=0.8, levels=4, porosity=0.6, feather=0.5, grain=0.006, seed=1283)
k    = peel_off(density=wet.smoothstep(0.02, 0.15), amount=0.16, size=0.05, rough=0.9, curl=0.2, seed=1284)
blis = scatter(count=240, density=in1, size=0.014, scale=(0.3, 1), outline="natural", seed=1285).height
d    = fine_detail(size=0.025, specks=0.4, pits=0.35, cracks=0.3, seed=1286)
grain = fbm(freq=90, octaves=5, gain=0.95, seed=1287)
wall = mix(mix("#cfc3a8", "#ded4bc", d.tint), mix("#8a7857", "#a4926f", d.tint), 0.9 * in1)
wall = mix(wall, "#6b4c2a", 0.95 * max(t1, max(0.9 * t2, 0.8 * t3))) * (0.6 + 0.8 * d.tone)
wall = mix(wall, mix("#a48f6d", "#bda988", grain) * (0.5 + d.tone), k.gone)
sm   = (fur.mask * (0.5 + 0.8 * salt)).clamp()
wall = mix(wall, mix("#dcd8cc", "#efebe2", grain), 0.9 * sm)
material(relief=0.007, tile_size=1.6, base=surface(albedo=wall, roughness=0.93 - 0.12 * in1, height=0.55 + 0.25 * blis - 0.55 * k.gone + 0.2 * k.gone * grain + sm * (0.15 + 0.25 * grain) + 0.12 * d.height))
