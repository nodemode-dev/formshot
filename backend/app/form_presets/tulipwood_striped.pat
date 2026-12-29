# Brazilian tulipwood, 30 cm across: candy stripes of rose, salmon and cream straight along the grain
rose  = 0.6  # depth of the pink
fib  = aniso_noise(scale=(250, 3), octaves=4, gain=0.7, seed=7075)

wide = warp(aniso_noise(scale=(18, 1), octaves=2, gain=0.6, seed=6429), amount=0.02, freq=2, octaves=2, seed=1143)
thin = warp(aniso_noise(scale=(90, 1), octaves=3, gain=0.7, seed=7754), amount=0.02, freq=2, octaves=2, seed=700)
band = (0.65 * wide + 0.45 * thin - 0.05).auto_levels()
wood = ramp((band + 0.25 * (rose - 0.6)).clamp(), [(0.05, "#ecd3a6"), (0.35, "#e2ab84"), (0.55, "#cf7a66"), (0.75, "#b24c4b"), (0.95, "#8a2f38")]) * (0.88 + 0.24 * fib)
material(relief=0.0003, tile_size=0.3, base=surface(albedo=wood, roughness=0.18 + 0.1 * fib, height=0.5 + 0.09 * fib + 0.03 * band))
