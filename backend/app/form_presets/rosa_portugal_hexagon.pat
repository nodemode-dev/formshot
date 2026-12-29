# Rose Portugal marble, 1.5 m across: in hexagons, soft rose with plum threads, honed
veins = 0.6        # strength of the veins
gloss = 0.62       # polish of the surface
t    = hex(count=(6, 7), gap=0.0032, bevel=0.004, height_var=0.08, wear=0.2, seed=1)
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
line = warp(fbm(freq=4, octaves=9, gain=0.57, mode="ridged", seed=23), by=flow, amount=0.22).smoothstep(0.72, 1)
stone = palette(id=t.id, colors=[(0.0, "#d3a598"), (0.33, "#e0b9ab"), (0.67, "#ebcdc0"), (1.0, "#c48f82")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#9a6a72", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
