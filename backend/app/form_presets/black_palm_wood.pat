# Black palm, 30 cm across: hard dark needles standing in tan pith, long broken pinstripes of a palm trunk
dark  = 0.6  # share of dark fibres
soft = fbm(freq=5, octaves=5, gain=0.6, seed=7605)
bed  = aniso_noise(scale=(130, 9), octaves=4, gain=0.75, seed=4027)
big  = scatter(count=int(900 + 2600 * dark), shape="line", size=0.055, scale=(0.35, 1), aspect=0.05, angle=90, angle_spread=5, profile="dome", rough=0.6, seed=4809)
thin = scatter(count=2600, shape="line", size=0.03, scale=(0.3, 1), aspect=0.035, angle=90, angle_spread=6, profile="dome", rough=0.7, seed=3720)
rod  = max(big.height, 0.75 * thin.height).smoothstep(0.1, 0.4)
r    = tile_random(big.id, seed=5902).value
pith = ramp(0.6 * bed + 0.4 * soft, [(0.2, "#a87c4c"), (0.8, "#d3ad78")])
material(relief=0.0009, tile_size=0.3, base=surface(albedo=mix(pith, mix("#241b16", "#4b3325", r), rod * 0.95), roughness=0.48 - 0.22 * rod + 0.1 * bed, height=0.45 + 0.3 * rod + 0.1 * bed))
