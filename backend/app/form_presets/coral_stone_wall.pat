# Coral stone wall, 1.6 m across: Swahili coast blocks sawn from reef, full of tubes, stars and brain-like folds, bleached cream and grey
pores = 0.6        # how open the coral is
grime = 0.4        # black mould and weather
m    = masonry(count=(4, 7), wear=0.55, mortar=0.5, gap=0.012, course_var=0.3, length_var=0.4, rounding=0.004, seed=771)
kind = tile_random(m.id, seed=772).value
d    = fine_detail(id=m.id, size=0.03, specks=0.5, pits=0.6, seed=773)
star = worley(scale=46, jitter=0.7, bend=0.2, seed=774)
cup  = star.f1.smoothstep(0.12, 0.34)
fold = warp(fbm(freq=20, octaves=2, gain=0.35, seed=775), amount=0.02, freq=9, seed=776)
maze = abs(fold - 0.5).smoothstep(0.015, 0.07)
tube = scatter(count=900, size=0.009, scale=(0.3, 1), profile="flat", outline="natural", seed=777).height
face = mix(mix(cup, maze, (kind - 0.4).smoothstep(0, 0.01)), 1 - tube, (kind - 0.72).smoothstep(0, 0.01))
bite = (1 - face) * (1 - m.gap) * (0.4 + 0.6 * pores)
col  = palette(id=m.id, colors=["#cfc3a9", "#ddd4bf", "#b9ae98", "#c7b190"], size=0.1, seed=778) * (0.5 + d.tone) * (1 - 0.6 * bite)
wall = mix(col, mix("#c9bfa9", "#e0d8c7", d.tint) * (0.5 + d.tone), m.gap)
soft = fbm(freq=4, octaves=9, gain=0.68, seed=779).levels(0.5, 0.75)
wall = mix(wall, "#55534b" * (0.5 + d.tone), soft * grime * 0.8)
material(relief=0.045, tile_size=1.6, base=surface(albedo=wall, roughness=0.93, height=m.height - 0.28 * bite + 0.06 * d.height))
