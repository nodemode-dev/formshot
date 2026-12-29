# Mesquite with turquoise inlay, 50 cm across: desert wood whose cracks and knots are packed with crushed blue-green stone, sanded flush
cracks_= 0.5  # how much is filled with stone
w    = wood_grain(ring_scale=6, ring_warp=0.8, fiber_scale=230, fiber_strength=0.5, knots=0.4, knot_size=0.025, checks=0, direction="y", seed=1670)
net  = worley(scale=6, stretch=2, along="y", bend=0.65, seed=180)
wide = fbm(freq=5, octaves=4, gain=0.55, seed=4314)
gap  = (0.02 + 0.16 * (wide - 0.62 + 0.3 * cracks_) - net.edge).smoothstep(0, 0.012)
eye  = (w.knots - 0.55).smoothstep(0, 0.1)
fill = max(gap, eye)
bits = worley(scale=90, bend=0.3, seed=6975)
r    = tile_random(bits.id, seed=5189).value
stone = ramp(r, [(0, "#1f7f7c"), (0.35, "#2f9d98"), (0.65, "#58b9ad"), (0.85, "#8bcdbb"), (1, "#5d5a3c")]) * (0.75 + 0.4 * bits.edge.smoothstep(0, 0.25))
soft = fbm(freq=3, octaves=6, gain=0.6, seed=8819)
wood = ramp(w.grain, [(0, "#4e2716"), (0.4, "#7f4526"), (0.75, "#a96a3d"), (1, "#c68b58")]) * (0.82 + 0.36 * soft)
wood = mix(wood, "#2c150c", fill.blur(0.003) * 0.6)
material(relief=0.0006, tile_size=0.5, base=surface(albedo=mix(wood, stone, fill), roughness=0.24 + 0.08 * w.grain - 0.06 * fill, height=0.6 + 0.08 * w.height * (1 - fill) - 0.04 * fill))
