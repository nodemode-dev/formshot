# Banded sandstone, 1 m across: rust and cream layers laid down at a slant by an old wind, sanded surface, single iron spots
slant = 0.5        # how the layers bend
beds = warp(waves(shape="sine", freq=(1, 9)), amount=0.09 * slant + 0.01, freq=2, octaves=4, seed=1)
lam  = warp(aniso_noise(scale=(2, 90), octaves=4, gain=0.6, seed=2), amount=0.06 * slant, freq=2, octaves=4, seed=1)
sand = fbm(freq=128, octaves=5, gain=0.9, seed=3)
d    = fine_detail(size=0.015, specks=0.6, pits=0.3, seed=4)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=5)
hue  = 0.45 * beds + 0.4 * lam + 0.25 * soft
stone = ramp(hue, [(0.2, "#8f4a2c"), (0.38, "#b46f45"), (0.52, "#cf9a6a"), (0.68, "#e0bd90"), (0.85, "#a85a38")]) * (0.4 + 0.7 * d.tone + 0.5 * sand)
iron = scatter(count=70, size=0.012, scale=(0.2, 1), rough=0.7, seed=6)
material(relief=0.004, tile_size=1.0, base=surface(albedo=mix(stone, "#56301f", iron * 0.75), roughness=0.9 + 0.06 * d.tone, height=0.5 + 0.3 * lam + 0.12 * d.height + 0.1 * sand))
