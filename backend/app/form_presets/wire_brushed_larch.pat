# Wire-brushed larch, 60 cm across: soft early wood scrubbed out so the hard rings stand up like contour ridges, smoked brown
depth = 0.6  # how deep it was brushed
smoke = 0.4  # smoked colour
w    = wood_grain(ring_scale=5, ring_warp=0.7, ring_strength=1, fiber_scale=240, fiber_strength=0.45, splinters=0.3, knots=0.3, knot_size=0.028, checks=0.06, direction="y", seed=4212)
line = w.grain.smoothstep(0.25, 0.8)
brush = scratches(count=3500, length=(0.02, 0.09), width=0.001, angle=90, angle_spread=3, seed=5998)
soft = fbm(freq=4, octaves=6, gain=0.62, seed=7168)
pale = ramp(line, [(0, "#d9ab70"), (0.5, "#b77640"), (1, "#8a4c24")])
dark = ramp(line, [(0, "#6b4c33"), (0.5, "#4f3322"), (1, "#8d6440")])
wood = mix(pale, dark, (smoke + 0.6 * (soft - 0.5)).clamp()) * (0.9 + 0.2 * soft)
wood = mix(mix(wood, "#4a2614", w.knots * 0.6), "#2b190f", 0.35 * brush * (1 - line))
material(relief=0.009, tile_size=0.6, base=surface(albedo=wood, roughness=0.62 + 0.15 * (1 - line), height=0.2 + (0.25 + 0.6 * depth) * line + 0.2 * w.knots - 0.08 * brush * (1 - line)))
