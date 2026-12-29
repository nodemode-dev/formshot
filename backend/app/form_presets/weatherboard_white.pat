# White weatherboards, 1.6 m across: lapped boards, brush marks, paint split along the grain, green at the lower edges
split = 0.35       # split and flaking paint
b    = planks(count=(1, 9), joints=False, gap=0, bevel=0, seed=1)
v    = b.uv.y
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=8, fiber_scale=200, fiber_strength=0.6, knots=0.15, checks=0.35, seed=2)
r    = tile_random(b.id, seed=3).value
lip  = v.smoothstep(0.94, 0.99)
under = v.smoothstep(0.1, 0.0)
k    = peel_off(height=v + 0.3 * w.height, id=b.id, density=0.4 + 0.6 * v, amount=0.02 + 0.22 * split, size=0.03, stretch=5, direction="x", seed=4)
brush = aniso_noise(scale=(6, 220), octaves=4, gain=0.7, seed=5)
soft = fbm(freq=6, octaves=8, gain=0.67, seed=6)
algae = (0.6 * v + 0.6 * soft - 0.85).smoothstep(0, 0.25) * 0.5
white = mix("#d3d2ca", "#efeee6", 0.5 * brush + 0.5 * r)
wood = ramp(w.grain, [(0, "#5f5348"), (0.5, "#8b7d6e"), (1, "#b0a293")])
material(relief=0.018, tile_size=1.6, base=surface(albedo=mix(mix(mix(white, "#97a07c", algae), wood, k.gone), "#39362f", under * 0.7), roughness=0.55 + 0.3 * k.gone, height=(0.75 * v + 0.12) * (1 - lip) + 0.05 * brush + 0.06 * k.height + 0.05 * w.height * k.gone))
