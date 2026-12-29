# Board-marked concrete, 2.4 m across: brutalist wall cast against rough upright boards of uneven depth, grain, knots and fins of grout at every seam
grime = 0.45       # rain streaks and soot
step = 0.6         # how much the boards differ in depth
b    = planks(count=(14, 3), direction="y", length_var=0.5, width_var=0.25, gap=0.003, bevel=0.001, wear=0.25, seed=981)
g    = wood_grain(uv=b.uv, id=b.id, ring_scale=7, fiber_scale=60, splinters=0.8, knots=0.5, checks=0.3, seed=982)
own  = tile_random(b.id, seed=983).value
fin  = b.gap * fbm(freq=24, octaves=4, seed=984).smoothstep(0.35, 0.6)
hh   = 0.6 * step * own + 0.28 * g.height + 0.45 * fin - 0.15 * g.checks
d    = fine_detail(size=0.025, specks=0.4, pits=0.4, seed=985)
soft = fbm(freq=4, octaves=9, gain=0.66, seed=986)
wall = mix("#8f8b83", "#aaa59b", soft.levels(0.3, 0.7)) * (0.55 + 0.9 * d.tone)
wall = wall * (0.82 + 0.3 * tile_random(b.id, seed=988).value) * (0.8 + 0.35 * g.grain)
pin  = scatter(count=500, size=0.004, scale=(0.2, 1), outline="natural", seed=989).height.smoothstep(0.1, 0.4)
wall = mix(wall, "#4a4640", 0.7 * pin)
age  = weather(hh, amount=grime, run_length=0.3, seed=990)
wall = mix(wall, wall * mix("#ffffff", "#6f6a60", 0.85), max(age.grime * 0.8, 0.8 * age.runs))
material(relief=0.016, tile_size=2.4, base=surface(albedo=wall, roughness=0.9, height=hh - 0.3 * pin + 0.06 * d.height))
