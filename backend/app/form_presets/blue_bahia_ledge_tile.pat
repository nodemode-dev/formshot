# Blue Bahia granite, 1.5 m across: in long tiles, a third staggered, cobalt clouds and cream drifts, left rough
veins = 0.6        # strength of the veins
gloss = 0.2       # polish of the surface
t    = tiles(count=(2, 9), row_offset=0.33, gap=0.002, bevel=0.0024, height_var=0.08, wear=0.3, seed=1)
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=7)
line = warp(fbm(freq=5, octaves=9, gain=0.66, seed=23), amount=0.06, freq=4, octaves=4, seed=24).smoothstep(0.56, 0.78) * 0.8
stone = palette(id=t.id, colors=[(0.0, "#2b4c80"), (0.33, "#4470a8"), (0.67, "#6d95c4"), (1.0, "#1f3560")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d9d3c0", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6e675d", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.014, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.6 * fbm(freq=9, octaves=8, gain=0.62, mode="ridged", seed=29)) * face * 0.6))
