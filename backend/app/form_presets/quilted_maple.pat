# Quilted maple, 50 cm across: puffy pillows of light and shade like a quilt seen under water, honey lacquer
puff  = 0.6  # depth of the pillows
c    = worley(scale=14, stretch=2, along="x", bend=0.45, seed=2270)
dome = (1 - c.f1).clamp().blur(0.004)
c2   = worley(scale=22, stretch=2, along="x", bend=0.5, seed=7764)
dome = 0.62 * dome + 0.38 * (1 - c2.f1).clamp().blur(0.002)
side = (offset(dome, shift=(0.006, 0.012)) - offset(dome, shift=(-0.006, -0.012))) * 2.6
grain = warp(aniso_noise(scale=(260, 6), octaves=4, gain=0.7, seed=5610), by_slope=dome, amount=0.02)
glow = (0.5 + side * (0.4 + puff) + 0.25 * (dome - 0.5)).clamp()
wood = ramp(0.65 * glow + 0.35 * grain, [(0.1, "#a06a34"), (0.4, "#c4904f"), (0.65, "#dcb074"), (0.95, "#ecd09d")])
material(relief=0.003, tile_size=0.5, base=surface(albedo=wood, roughness=0.15 + 0.12 * (1 - glow), height=0.4 + 0.4 * dome * puff + 0.03 * grain))
