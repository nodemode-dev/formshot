# Red sandstone, 1.5 m across: stacked in straight rows, fine red sand in faint beds, left rough
veins = 0.6        # strength of the beds
gloss = 0.2       # polish of the surface
t    = tiles(count=(3, 9), row_offset=0, gap=0.0032, bevel=0.0032, height_var=0.08, wear=0.3, seed=1)
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=7)
beds = warp(aniso_noise(scale=(2, 30), octaves=6, gain=0.62, seed=23), amount=0.012, freq=5, octaves=4, seed=24)
line = beds.smoothstep(0.52, 0.8) * 0.6
stone = palette(id=t.id, colors=[(0.0, "#91503a"), (0.33, "#a65f45"), (0.67, "#b87456"), (1.0, "#7f4432")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d8a383", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6e675d", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.014, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.6 * fbm(freq=9, octaves=8, gain=0.62, mode="ridged", seed=29)) * face * 0.6))
