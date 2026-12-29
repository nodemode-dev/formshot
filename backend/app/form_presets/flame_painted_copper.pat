# Flame-painted copper, 25 cm across: copper drawn over with a small hot flame, feathers of orange, magenta, purple and gold curling through each other
heat = 0.5         # how far the colours have run
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=275) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=282) - 0.5)
st   = warp(aniso_noise(scale=(5, 22), octaves=5, gain=0.6, seed=289), by=flow, amount=0.35).auto_levels()
wide = warp(fbm(freq=3, octaves=3, gain=0.45, seed=296), by=flow, amount=0.2).auto_levels()
v    = (0.55 * wide + 0.45 * st + 0.6 * (heat - 0.5)).clamp()
hair = aniso_noise(scale=(300, 6), octaves=3, gain=0.8, seed=303)
col  = ramp(v, [(0, "#e3a37c"), (0.16, "#df8f56"), (0.3, "#d0644f"), (0.42, "#b95a7e"), (0.53, "#9270b4"), (0.64, "#7b93c9"), (0.75, "#a9bfc0"), (0.86, "#e2c47e"), (1, "#e6a06a")])
dent = worley(scale=9, bend=0.2, seed=310).f1.pow(1.5)
material(relief=0.008, tile_size=0.25, base=surface(albedo=col * (0.9 + 0.16 * hair), metallic=1, roughness=0.16 + 0.12 * hair + 0.08 * st, height=0.4 + 0.5 * dent + 0.05 * hair))
