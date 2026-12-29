# Toon mud, 2 m across: soft kneaded mud with flat glossy puddles, pale rims round the water, fat bubbles and round footprints of drops
wetn = 0.5         # how much water stands
f    = warp(fbm(freq=4, octaves=2, gain=0.4, seed=441), amount=0.1, freq=3, octaves=1, seed=442)
brush = warp(fbm(freq=8, octaves=3, gain=0.45, seed=443), amount=0.03, freq=6, seed=444)
lvl  = 0.38 + 0.16 * wetn
pud  = (lvl - f).smoothstep(0, 0.008)
rim  = (0.022 - abs(f - lvl - 0.012)).smoothstep(0, 0.006) * (1 - pud)
dr   = scatter(count=130, size=0.03, scale=(0.3, 1), softness=1, evenness=0.7, outline="clean", seed=445)
ring = (0.13 - abs(dr.height - 0.2)).smoothstep(0, 0.05) * (1 - pud)
hol  = dr.height.smoothstep(0.35, 0.5) * (1 - pud)
fold = warp(waves(shape="sine", freq=(4, 9)), amount=0.12, freq=3, octaves=2, seed=446)
col  = mix("#7a5236", "#936645", fold.smoothstep(0.42, 0.5))
col  = mix(col, "#ab7d56", (fold + 0.3 * (brush - 0.5)).smoothstep(0.82, 0.86))
col  = mix(mix(mix(col, "#bd9068", ring * 0.8), "#5c3a2a", hol * 0.8), "#c49a70", rim * 0.8)
wat  = mix(mix("#4f4a4a", "#6e7472", (lvl - f).smoothstep(0.03, 0.036)), "#a8c0c4", (0.012 - abs(lvl - f - 0.02)).smoothstep(0, 0.004) * brush.smoothstep(0.45, 0.5))
material(relief=0.04, tile_size=2.0, base=surface(albedo=mix(col, wat, pud), roughness=mix(0.7 - 0.2 * fold, 0.06, pud), height=mix(0.45 + 0.6 * (f - lvl) + 0.14 * fold + 0.1 * ring - 0.12 * hol + 0.06 * rim, 0.42, pud)))
