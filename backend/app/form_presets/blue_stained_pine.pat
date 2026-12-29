# Blue-stained pine, 1 m across: beetle-killed pine, steel blue fungus running in wedges through honey boards
blue  = 0.5  # how far the stain has spread
b    = planks(count=(5, 1), direction="y", joints=False, gap=0.0015, bevel=0.003, height_var=0.08, wear=0.2, width_var=0.25, seed=978)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=6, ring_warp=0.45, fiber_scale=240, fiber_strength=0.45, knots=0.35, knot_size=0.015, checks=0.05, seed=7008)
r    = tile_random(b.id, seed=6142).value
side = (b.uv.x - 0.5).abs() * 2
reach = aniso_noise(scale=(20, 2), octaves=4, gain=0.6, seed=507)
wisp = aniso_noise(scale=(170, 5), octaves=3, gain=0.7, seed=6529)
stain = (side * 0.7 + 0.8 * reach + 0.25 * wisp + 0.5 * (r - 0.5) - 1.35 + 0.9 * blue).smoothstep(0, 0.3)
warm = ramp(w.grain, [(0, "#b57a3c"), (0.45, "#d6a35e"), (1, "#edcf98")]) * (0.88 + 0.2 * r)
cold = ramp(w.grain, [(0, "#3f4d58"), (0.45, "#6c7f8a"), (1, "#a4b1b2")])
wood = mix(mix(warm, cold, stain * 0.88), "#5a2f18", w.knots * 0.8)
material(relief=0.0016, tile_size=1, base=surface(albedo=mix(wood, "#2a2018", b.gap), roughness=0.4 + 0.12 * (1 - w.grain), height=0.75 * b.height + 0.18 * w.height * (1 - b.gap)))
