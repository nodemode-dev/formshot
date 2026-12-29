# Jerusalem limestone, 70 cm across: in small hexagons, honey clouds with tiny shells, honed
veins = 0.6        # strength of the veins
gloss = 0.62       # polish of the surface
t    = hex(count=(14, 16), gap=0.004, bevel=0.004, height_var=0.08, wear=0.15, seed=1)
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.08, seed=7)
line = warp(fbm(freq=5, octaves=9, gain=0.66, seed=23), amount=0.06, freq=4, octaves=4, seed=24).smoothstep(0.56, 0.78) * 0.8
stone = palette(id=t.id, colors=[(0.0, "#d6bd90"), (0.33, "#e0cba4"), (0.67, "#c9ac7c"), (1.0, "#ead9b8")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#a98350", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#8a847a", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.0022, tile_size=0.7, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height) * face * 0.35))
