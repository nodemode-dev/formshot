# Mappa burl, 50 cm across: pale yellow poplar burl, islands of plain wood between storms of little dark curls
storm = 0.5  # share of curled areas
isle = warp(fbm(freq=4, octaves=4, gain=0.5, seed=7440), amount=0.05, freq=5, octaves=3, seed=8290)
busy = (isle + 0.5 * storm).smoothstep(0.66, 0.84)
flow = vec2(fbm(freq=12, octaves=3, seed=2428) - 0.5, fbm(freq=12, octaves=3, seed=3813) - 0.5)
wire = warp(fbm(freq=18, octaves=4, gain=0.55, mode="ridged", seed=2127), by=flow, amount=0.05)
comma = scatter(count=2600, density=busy, shape="leaf", size=0.011, scale=(0.3, 1), aspect=0.4, profile="dome", seed=305)
grain = warp(aniso_noise(scale=(200, 7), octaves=4, gain=0.7, seed=1603), by=flow, amount=0.05)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=6716)
wood = ramp(0.5 * grain + 0.5 * soft, [(0.2, "#d3af75"), (0.6, "#e6cb98"), (0.9, "#f0dfb8")])
curls = (wire.smoothstep(0.55, 0.95) * busy)
wood = mix(mix(wood, "#b98444", curls * 0.65), "#5d3a1f", comma.height.smoothstep(0.15, 0.6) * 0.8)
material(relief=0.0004, tile_size=0.5, base=surface(albedo=wood, roughness=0.2 + 0.1 * grain, height=0.5 + 0.08 * grain + 0.06 * curls))
