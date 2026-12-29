# Whitewashed pine boards, 1.6 m across: thin lime paint rubbed into the grain, knots bleeding yellow through it
paint = 0.6        # how thickly the wash covers
b    = planks(count=(10, 1), direction="y", joints=False, gap=0.004, bevel=0.005, wear=0.4, height_var=0.12, width_var=0.2, seed=1)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=7, ring_warp=0.45, fiber_scale=240, knots=0.5, knot_size=0.016, checks=0.1, seed=2)
r    = tile_random(b.id, seed=3).value
brush = aniso_noise(scale=(260, 5), octaves=4, gain=0.7, seed=4)
hold = (0.75 * (1 - w.grain) + 0.5 * brush + 0.3 * r - 0.95 + paint).smoothstep(0, 0.6)
pine = ramp(w.grain, [(0, "#c79a63"), (0.5, "#a9743f"), (1, "#84532a")])
wash = mix("#dcd8cc", "#efece2", brush)
wood = mix(mix(pine, wash, hold * 0.93), "#b98a4a", w.knots * 0.55)
material(relief=0.003, tile_size=1.6, base=surface(albedo=mix(wood, "#3a3027", b.edge.smoothstep(0.4, 1)), roughness=0.8 - 0.1 * w.grain, height=0.72 * b.height + 0.2 * w.height + 0.05 * brush * hold))
