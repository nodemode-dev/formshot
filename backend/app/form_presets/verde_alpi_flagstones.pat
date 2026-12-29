# Green Alpi marble, 1.5 m across: in random lengths and courses with pale joints, weathered to a dusty green with white veins, worn by feet
veins = 0.6        # strength of the veins
gloss = 0.5       # polish of the surface
t    = ashlar(count=(4, 7), course_var=0.7, length_var=0.7, gap=0.006, bevel=0.0032, height_var=0.1, wear=0.35, seed=61)
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=47)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=61) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=62) - 0.5)
net  = warp(worley(scale=6, bend=0.7, seed=63).border, by=flow, amount=0.16)
thin = warp(worley(scale=17, bend=0.7, seed=64).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=65).smoothstep(0.32, 0.6)
stone = palette(id=t.id, colors=[(0.0, "#4a6f5e"), (0.33, "#5d8270"), (0.67, "#769884"), (1.0, "#3d6050")], size=0.16, speckle=0.3, seed=49) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#a9c7b4", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=42).value
joint = mix("#a8a194", "#cfc8ba", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.003, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.14 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
