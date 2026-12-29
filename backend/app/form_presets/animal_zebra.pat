# Zebra print plush, 40 cm across: black stripes that split and join on cream, short dense pile
pile  = 0.5        # height of the pile
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=2) - 0.5)
band = warp(waves(shape="triangle", freq=(2, 9)), by=flow, amount=0.3)
col  = mix("#e8e1d2", "#343133", (band + 0.25 * (fbm(freq=9, octaves=3, gain=0.5, seed=3) - 0.5)).smoothstep(0.47, 0.53))
hair = aniso_noise(scale=(130, 60), octaves=4, gain=0.85, seed=6)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=7)
lie  = fbm(freq=5, octaves=5, gain=0.55, seed=8)
material(relief=0.01, tile_size=0.4, base=surface(albedo=col * (0.55 + 0.35 * hair + 0.3 * nap + 0.15 * lie), roughness=0.84, height=pile * (0.6 * hair + 0.35 * nap) + 0.3 * lie))
