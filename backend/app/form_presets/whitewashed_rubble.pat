# Whitewashed stone wall, 1.6 m across: field stones under a hundred coats of whitewash, joints filled soft and round, flakes gone to grey stone
lost = 0.3         # whitewash fallen off
m    = masonry(count=(6, 9), style="rubble", wear=0.7, mortar=0.7, uneven=0.6, seed=836)
h    = m.height.blur(0.006) * 0.75 + 0.25 * m.height
soft = fbm(freq=5, octaves=9, gain=0.68, seed=843)
k    = peel_off(height=h, density=soft, amount=0.03 + 0.45 * lost, size=0.035, rough=0.6, curl=0.4, seed=850)
brush = fbm(freq=40, octaves=5, gain=0.72, seed=857)
d    = fine_detail(id=m.id, size=0.03, specks=0.4, pits=0.3, seed=864)
w    = weather(h, amount=0.45, seed=871)
white = mix(mix("#d8d5ca", "#efece2", 0.5 * brush + 0.5 * d.tone), "#a7a08d", w.grime * 0.6)
stone = palette(id=m.id, colors=["#7d776c", "#958c7c", "#6a675f", "#8d7f6a"], size=0.1, seed=878) * (0.5 + d.tone)
material(relief=0.045, tile_size=1.6, base=surface(albedo=mix(white, stone, k.gone), metallic=0, roughness=0.86 + 0.1 * d.tone, height=h + 0.03 * brush * (1 - k.gone) - 0.03 * k.gone + 0.03 * d.height))
