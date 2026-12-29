# Crinkled metallic leather, 25 cm across: silver foil over soft lambskin, crushed into sharp little creases, foil rubbed off along the folds
rubbed = 0.35      # foil worn off the folds
c1   = worley(scale=9, bend=0.35, seed=2891)
c2   = worley(scale=21, bend=0.35, seed=2892)
c3   = worley(scale=46, bend=0.35, seed=2893)
r2   = tile_random(c2.id, seed=2895).value
r3   = tile_random(c3.id, seed=2896).value
h    = 0.45 * c1.f1 + 0.3 * c2.f1 + 0.16 * c3.f1
peak = max(max((0.05 - c1.border).smoothstep(0, 0.05), (0.06 - c2.border).smoothstep(0, 0.06) * 0.8), (0.07 - c3.border).smoothstep(0, 0.07) * 0.45)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=2897)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2898)
off  = (peak * (0.4 + soft) + 0.15 * fine - 0.95 + 0.7 * rubbed).smoothstep(0, 0.06)
foil = mix("#b9bcc2", "#e4e4e2", 0.4 * r2 + 0.3 * r3 + 0.3 * soft)
skin = mix("#54585f", "#7d8188", fine)
material(relief=0.045, tile_size=0.25, base=surface(albedo=mix(foil, skin, off), metallic=1 - off, roughness=mix(0.2 + 0.12 * fine + 0.1 * r3, 0.6, off), height=h + 0.02 * soft))
