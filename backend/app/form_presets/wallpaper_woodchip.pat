# Woodchip wallpaper, 30 cm across: splinters of wood pressed in the paper, softened by many coats of white emulsion paint
chips = 0.7   # height of the chips
grimy = 0.3   # grey in the hollows
big  = scatter(count=420, shape="chip", size=0.013, scale=(0.4, 1), aspect=0.4, evenness=0.5, profile="flat", rough=0.6, seed=61)
thin = scatter(count=900, shape="line", size=0.012, scale=(0.3, 1), aspect=0.16, evenness=0.4, profile="flat", rough=0.7, seed=62)
nap  = fbm(freq=80, octaves=5, gain=0.85, seed=63)
lie  = fbm(freq=6, octaves=6, gain=0.6, seed=64)
form = (max(big.height, 0.7 * thin.height)).blur(0.0016)
low  = (1 - cavity(form, radius=0.012)).clamp()
col  = mix("#dcdad0", "#eceae1", 0.5 * lie + 0.5 * nap)
material(relief=0.0032, tile_size=0.3, base=surface(albedo=mix(col, "#a7a194", grimy * (0.7 * low + 0.35 * lie * (1 - form)).clamp()), roughness=0.66 + 0.18 * nap - 0.1 * form, height=chips * form + 0.16 * nap + 0.08 * lie))
