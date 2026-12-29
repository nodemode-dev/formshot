# Imperial porphyry, 15 cm across: the purple stone of emperors: small rose and white crystals strewn thick through deep plum ground

crystals = 0.7     # how many pale crystals
big = scatter(count=700, shape="square", size=0.011, scale=(0.35, 1), profile="flat", outline="natural", rough=0.35, value=(0.3, 1), seed=791)
small = scatter(count=3200, shape="chip", size=0.0042, scale=(0.3, 1), profile="flat", value=(0.3, 1), seed=792)
black = scatter(count=500, shape="line", size=0.008, scale=(0.3, 1), aspect=0.2, seed=793)
ob, os = tile_random(big.id, seed=794).value, tile_random(small.id, seed=795).value
b1 = (big.height > 0.1) * (crystals + 0.1 > ob)
s1 = (small.height > 0.1) * (crystals + 0.1 > os)
d = fine_detail(size=0.02, specks=0.4, pits=0.05, seed=796)
cloud = fbm(freq=6, octaves=7, gain=0.62, seed=797)
bed = mix("#4a1f31", "#6b3347", cloud) * (0.7 + 0.6 * d.tone)
pale = ramp(ob, [(0, "#e3cfc8"), (0.45, "#d7a9a4"), (0.75, "#c58d8f"), (0.95, "#efe6df")])
tiny = ramp(os, [(0, "#d3a7a4"), (0.6, "#b27880"), (1, "#e2cdc6")])
stone = mix(mix(bed, tiny, 0.85 * s1), pale * (0.75 + 0.5 * d.tone), b1)
stone = mix(stone, "#26181e", 0.8 * (black > 0.4) * (1 - b1))
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.11 + 0.1 * d.tone, height=0.5 + 0.1 * d.height + 0.02 * b1))
