# Moire taffeta, 40 cm across: watered silk in wine, ripples of light and dark running over fine ribs
water = 0.7        # strength of the watering
rib  = waves(shape="sine", freq=(0, 64))
fine = waves(shape="sine", freq=(0, 64), phase=0.3)
flow = warp(aniso_noise(scale=(3, 9), octaves=4, gain=0.5, seed=1), amount=0.06, freq=3, octaves=3, seed=2)
line = 0.5 + 0.5 * sin(flow * 6.2832 * 11)
edge = line.smoothstep(0.35, 0.65)
yarn = aniso_noise(scale=(20, 512), octaves=2, gain=0.7, seed=3)
col  = mix("#4a1226", "#a8546e", 0.25 + water * 0.55 * edge * (0.6 + 0.4 * line) + 0.15 * yarn + 0.08 * rib)
material(relief=0.0016, tile_size=0.4, base=surface(albedo=col, roughness=0.46 - 0.2 * edge * water + 0.08 * yarn, height=0.45 * rib * (1 - 0.6 * edge) + 0.2 * edge + 0.1 * fine))
