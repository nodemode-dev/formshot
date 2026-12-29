# Milk paint, 80 cm across: chalky paint on broad upright boards of three lengths, rubbed back on the grain
rubbed = 0.45      # how much is rubbed back to the wood
soft = fbm(freq=4, octaves=8, gain=0.66, seed=32)
t    = planks(count=(5, 3), direction="y", joints=True, gap=0.0016, bevel=0.003, height_var=0.1, wear=0.3, seed=33)
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=8, ring_warp=0.4, fiber_scale=220, fiber_strength=0.6, knots=0.3, direction="y", seed=34)
d    = fine_detail(size=0.02, specks=0.35, pits=0.2, seed=35)
gone = (0.55 * soft + 0.45 * w.grain + 0.3 * (1 - t.height.smoothstep(0.3, 1)) - 0.95 + 0.7 * rubbed).smoothstep(0, 0.12)
wood = mix("#7a5434", "#b98a5c", w.grain) * (0.8 + 0.3 * d.tone)
col  = mix(mix("#b48a35", "#c9a254", (0.6 * soft + 0.4 * d.tone)), wood, gone)
col  = mix("#2a2019", col, t.height.smoothstep(0.05, 0.5))
material(relief=0.0025, tile_size=0.8, base=surface(albedo=col, roughness=(0.82 - 0.2 * gone).clamp(), height=0.7 * t.height + 0.14 * w.height + 0.06 * (1 - gone) + 0.04 * d.height))
