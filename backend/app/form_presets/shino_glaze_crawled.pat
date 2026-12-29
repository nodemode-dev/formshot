# Shino glaze, 12 cm across: thick milk-white glaze drawn back in islands, pinholes, fire-red scorch at the edges of the gaps
crawl = 0.4        # how far the glaze drew back
depth = 0.5        # depth of the relief
w    = worley(scale=11, bend=0.7, seed=610)
fld  = warp(fbm(freq=4, octaves=4, gain=0.55, seed=617), amount=0.05, seed=626)
gapw = 0.03 + 0.26 * crawl * (fld - 0.3).clamp()
gap  = (gapw - w.border).smoothstep(-0.02, 0.05) * fld.smoothstep(0.42, 0.55)
near = gap.blur(0.012).smoothstep(0.02, 0.6)
pin_ = scatter(count=620, size=0.0065, scale=(0.2, 1), softness=0.7, outline="natural", seed=634)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=645)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=652)
fat  = fbm(freq=14, octaves=3, gain=0.5, seed=661)
red  = (near + 0.7 * (fld - 0.5) + 0.6 * pin_.height).smoothstep(0.1, 0.8)
clay = mix("#8a4526", "#bb6b40", 0.5 * soft + 0.5 * fine)
material(relief=0.014, tile_size=0.12, base=surface(albedo=mix(mix(mix("#e6dccb", "#f0eae0", fat), "#cf7446", red * 0.8), clay, max(gap, pin_.height.smoothstep(0.5, 0.9) * 0.8)),
    roughness=mix(0.2 + 0.12 * soft, 0.8, gap), height=(0.55 + 0.3 * fat - 0.45 * gap + 0.15 * near * (1 - gap) - 0.2 * pin_.height + 0.02 * fine) * (0.4 + 1.2 * depth)))
