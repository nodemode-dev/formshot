# Cross-hatched black leather, 20 cm across: fine pressed cross lines
worn  = 0.25       # rubbed paler on the high spots
gloss = 0.65       # shine
a    = waves(shape="triangle", freq=(56, 28))
b    = waves(shape="triangle", freq=(-56, 28))
gr   = (0.7 * a + 0.4 * b * (1 - a) + 0.15 * fbm(freq=60, octaves=4, gain=0.8, seed=1)).clamp()
soft = fbm(freq=4, octaves=8, gain=0.64, seed=5)
fine = fbm(freq=120, octaves=4, gain=0.9, seed=6)
rub  = (soft.smoothstep(0.45, 0.7) * gr.smoothstep(0.55, 0.9) * worn).clamp()
hide = mix("#1c1c1e", "#2a2a2d", (0.65 * gr + 0.35 * soft).clamp()) * (0.86 + 0.28 * fine)
hide = mix(hide, "#48484c", rub)
material(relief=0.002, tile_size=0.2, base=surface(albedo=hide, roughness=(1 - gloss + 0.14 * (1 - gr) - 0.1 * rub + 0.08 * soft).clamp(), height=0.8 * gr + 0.08 * fine))
