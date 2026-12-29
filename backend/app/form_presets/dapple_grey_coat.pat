# Dapple grey horse coat, 1 m across: pale round dapples ringed by a dark smoky net, fading over the flank
dapples = 0.75     # contrast of the dapples
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=341) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=342) - 0.5))
hair = warp(aniso_noise(scale=(256, 30), octaves=3, gain=0.75, seed=343), by=flow, amount=0.04)
tuft = warp(aniso_noise(scale=(51, 20), octaves=3, gain=0.6, seed=344), by=flow, amount=0.04)

w    = worley(scale=11, jitter=0.8, bend=0.35, seed=345)
r    = tile_random(w.id, seed=346).value
fade = fbm(freq=2, octaves=4, gain=0.5, seed=347)
bright = (0.52 + 0.12 * (r - 0.5) - w.f1).smoothstep(-0.05, 0.3) * (0.55 + 0.45 * r)
tone = warp(bright, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.015)
net  = mix("#5b5d60", "#8f8f8e", fade.smoothstep(0.3, 0.7))
col  = mix(net, "#e3e1db", tone * dapples) * (0.7 + 0.5 * hair)
flea = scatter(count=500, size=0.0022, scale=(0.4, 1), softness=0.5, seed=348).height
material(relief=0.004, tile_size=1, base=surface(albedo=mix(col, "#6b4a3a", flea * 0.6), roughness=0.52 + 0.15 * hair, height=0.4 * hair + 0.3 * tuft + 0.2 * fade))
