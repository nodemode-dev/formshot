# Rose gold, 80 cm across: pinched into soft dents like beaten foil
ripple = 0.5    # depth of the ripples
dirt = 0.3         # grime in the hollows and finger marks
a    = warp(worley(scale=7, bend=0.8, seed=134).f1, amount=0.05, freq=5, octaves=2, seed=135).blur(0.01)
b    = aniso_noise(scale=(300, 4), octaves=3, gain=0.8, seed=136)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#d3a08c", "#eec4b2", (0.6 + 0.2 * a + 0.2 * b).clamp())
col  = mix(col, "#ac8172", mark * 0.5)
material(relief=0.03, tile_size=0.8, base=surface(albedo=col, metallic=1, roughness=(0.06 + 0.05 * b + 0.15 * mark).clamp(), height=ripple * a * 1.4 + 0.002 * b))
