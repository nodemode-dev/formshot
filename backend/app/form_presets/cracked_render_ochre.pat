# Failing ochre render, 1.5 m across: long cracks, blown patches fallen from pink brick rubble and grey scratch coat
fallen = 0.4       # how much render has come off
soft = fbm(freq=4, octaves=8, gain=0.66, seed=1)
fall = fbm(freq=2, octaves=10, gain=0.6, seed=2)
lost = (fall - 0.76 + 0.42 * fallen).smoothstep(0, 0.008)
m    = masonry(count=(7, 16), style="coursed", wear=0.7, mortar=0.7, seed=3)
crk  = fractures(mode="network", scale=4, width=0.004, width_var=0.8, wiggle=0.6, branches=0.9, seed=4)
d    = fine_detail(size=0.02, specks=0.4, pits=0.35, seed=5)
trow = fbm(freq=8, octaves=5, gain=0.55, seed=6)
och  = palette(colors=[(0, "#c08a45"), (0.5, "#d3a25c"), (0.8, "#b57a3c"), (1, "#dfbb80")], size=0.2, seed=7) * (0.5 + d.tone)
och  = mix(och, "#6d5a44", max(crk.depth.smoothstep(0.15, 0.5) * 0.8, soft.smoothstep(0.55, 0.8) * 0.3))
brick = mix(mix("#8c4a38", "#b87560", m.tone), mix("#a89c8a", "#cbbfac", d.tone), m.gap)
coat = 1 - lost
scr  = (coat.blur(0.01) - 0.2).smoothstep(0, 0.2) * lost
wall = mix(brick, mix("#9b958a", "#b8b1a4", d.tone), scr)
material(relief=0.024, tile_size=1.5, base=surface(albedo=mix(wall, och, coat), roughness=0.92, height=mix(0.42 * m.height, 0.75 + 0.1 * trow - 0.2 * crk.depth, coat) + 0.04 * d.height))
