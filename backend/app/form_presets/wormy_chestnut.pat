# Wormy chestnut, 60 cm across: cathedral grain peppered with pinholes and short tunnels, dark rims where the worms went
worms = 0.5  # how many holes
w    = wood_grain(ring_scale=7, ring_warp=0.5, fiber_scale=260, fiber_strength=0.6, knots=0.06, checks=0.1, direction="y", seed=630)
area = fbm(freq=4, octaves=4, gain=0.5, seed=1884).smoothstep(0.3, 0.7)
hole = scatter(count=int(60 + 420 * worms), density=0.15 + 0.85 * area, size=0.0045, scale=(0.35, 1), outline="natural", rough=0.3, profile="flat", seed=242)
bore = scatter(count=int(10 + 60 * worms), density=0.2 + 0.8 * area, shape="line", size=0.026, scale=(0.3, 1), aspect=0.13, angle=90, angle_spread=50, profile="flat", rough=0.6, seed=6839)
pit  = max(hole.height, bore.height).threshold(0.3)
halo = pit.blur(0.006).smoothstep(0.02, 0.45)
soft = fbm(freq=3, octaves=7, gain=0.62, seed=4421)
wood = ramp(w.grain, [(0, "#6b4a2c"), (0.4, "#93703f"), (0.75, "#b6925d"), (1, "#cbab78")]) * (0.8 + 0.4 * soft)
wood = mix(mix(wood, "#40291a", halo * 0.55), "#1e130c", pit)
material(relief=0.0025, tile_size=0.6, base=surface(albedo=wood, roughness=0.52 + 0.3 * pit + 0.1 * (1 - w.grain), height=0.75 + 0.1 * w.height - 0.7 * pit))
