# Heat-tinted titanium, 40 cm across: straw, violet and blue run in bands away from two torch passes
heat = 0.6         # how far the colour has spread
line = warp(waves(shape="triangle", freq=(0, 2)), amount=0.05, freq=3, octaves=4, seed=1)
soft = fbm(freq=9, octaves=6, gain=0.62, seed=2)
t    = (line * (0.8 + 0.5 * heat) + 0.1 * (soft - 0.5)).clamp()
tint = ramp(t, [(0, "#bdb9b2"), (0.22, "#d6c08c"), (0.38, "#c98c66"), (0.5, "#b07ba6"), (0.62, "#7f8fd6"), (0.76, "#8fc3dc"), (0.9, "#c8c9b4"), (1, "#a7a19c")])
brush = aniso_noise(scale=(5, 420), octaves=3, gain=0.8, seed=3)
bead = line.smoothstep(0.96, 1)
rip  = waves(shape="sine", freq=(60, 0)) * bead
material(relief=0.002, tile_size=0.4, base=surface(albedo=tint * (0.93 + 0.12 * brush), metallic=1, roughness=0.24 + 0.14 * brush + 0.15 * bead, height=0.3 + 0.06 * brush + 0.35 * bead + 0.2 * rip))
