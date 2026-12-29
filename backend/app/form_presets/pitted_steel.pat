# Pitted steel, 10 cm across: ground steel eaten by round-bottomed pits that run together, brown rust at the bottom, clean bright land between
pits_ = 0.45       # how far the pitting has gone
a    = scatter(count=int(60 + 260 * pits_), size=0.045, scale=(0.12, 1), softness=1, rough=0.8, outline="natural", seed=483)
b    = scatter(count=int(300 + 900 * pits_), size=0.012, scale=(0.2, 1), softness=1, rough=0.8, outline="natural", seed=490)
pit  = warp(max(a.height, 0.6 * b.height), amount=0.006, freq=18, octaves=4, seed=497)
hole = pit.smoothstep(0.08, 0.7)
grind = aniso_noise(scale=(6, 260), octaves=3, gain=0.8, seed=504)
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, seed=511)
red  = pit.smoothstep(0.22, 0.32).threshold(0.5)
halo = pit.blur(0.01).smoothstep(0.08, 0.35)
rust = palette(colors=["#5a321f", "#84502f", "#a56c3f", "#3f2820"], size=0.03, seed=518) * (0.5 + d.tone)
material(relief=0.035, tile_size=0.1, base=surface(albedo=mix(mix(mix("#a3a6a8", "#d3d5d6", grind), "#8d7c6c", halo * 0.6), rust, red), metallic=1 - red, roughness=mix(0.24 + 0.16 * grind + 0.15 * halo, 0.92, red), height=1 - 0.9 * hole + 0.1 * d.height * red + 0.02 * grind))
