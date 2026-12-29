# Dupioni silk, 25 cm across: emerald warp crossed by black, thick knots and slubs running with the weft
slub = 0.6         # thick knots in the weft
w    = weave(count=330, rows=230, width=1.0, across_width=1.05, rough=0.25, fibres=8, hairs=0.05, seed=1)
run  = aniso_noise(scale=(5, 200), octaves=3, gain=0.65, seed=2)
knot = scatter(count=170, shape="line", size=0.045, scale=(0.2, 1), aspect=0.04, angle=0, angle_spread=1, value=(0.4, 1), seed=3)
thick = max(run.smoothstep(0.6, 0.85) * 0.6, knot.height) * slub
sheen = fbm(freq=3, octaves=4, gain=0.5, seed=4)
cloth = mix(mix("#0f5a48", "#36a383", w.tone), mix("#10201c", "#2c4a40", w.tone), w.across * 0.6) * (0.75 + 0.3 * sheen + 0.35 * thick)
material(relief=0.004, tile_size=0.25, base=surface(albedo=cloth, roughness=0.36 + 0.12 * w.fray - 0.06 * sheen, height=0.3 * w.height + 0.55 * thick + 0.25 * sheen))
