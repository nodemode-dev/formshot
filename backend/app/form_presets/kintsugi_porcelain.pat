# Mended porcelain, 30 cm across: broken white shards joined again in raised gold, ash speckle under a soft glaze
gold = 0.5         # width of the gold seams
f    = fractures(mode="network", scale=4, width=0.014, width_var=0.35, wiggle=0.12, branches=0.45, reach=0.16, rough=0.1, seed=1)
seam = f.depth.smoothstep(0.5 - 0.4 * gold, 0.62 - 0.4 * gold)
bead = f.depth.smoothstep(0.1, 0.9).pow(0.5)
r    = tile_random(f.id, seed=2).value
speck = scatter(count=900, size=0.0024, scale=(0.2, 1), rough=0.8, seed=3)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=4)
fine = fbm(freq=60, octaves=4, gain=0.75, seed=5)
white = mix("#dcd9d0", "#f3f1ea", 0.5 * soft + 0.5 * r)
white = mix(white, "#7a6a56", speck * 0.55)
au   = mix("#d2a045", "#f3d58f", fine)
g    = seam.threshold(0.5)
material(relief=0.004, tile_size=0.3, base=surface(albedo=mix(white, au, g), metallic=g, roughness=mix(0.1 + 0.08 * soft, 0.2 + 0.14 * fine, g), height=0.5 + 0.08 * r + 0.1 * soft + 0.35 * seam * bead))
