# Jerusalem limestone, 1.5 m across: in random lengths and courses, honey clouds with tiny shells, worn by feet
veins = 0.6        # strength of the veins
gloss = 0.5       # polish of the surface
t    = ashlar(count=(3, 5), course_var=0.6, length_var=0.6, gap=0.0024, bevel=0.0032, height_var=0.1, wear=0.35, seed=1)
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
line = warp(fbm(freq=5, octaves=9, gain=0.66, seed=23), amount=0.06, freq=4, octaves=4, seed=24).smoothstep(0.56, 0.78) * 0.8
stone = palette(id=t.id, colors=[(0.0, "#d6bd90"), (0.33, "#e0cba4"), (0.67, "#c9ac7c"), (1.0, "#ead9b8")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#a98350", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6b645a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.003, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.14 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
