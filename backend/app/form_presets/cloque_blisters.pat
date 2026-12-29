# Cloque, 30 cm across: cloth of two layers that rises in crinkled blisters between sunk seams, frosty lilac evening fabric
rise = 0.65        # height of the blisters
c    = worley(scale=9, jitter=0.75, bend=0.35, seed=606)
dome = c.border.smoothstep(0, 0.34)
crk  = warp(fbm(freq=26, octaves=5, gain=0.62, mode="ridged", seed=636), amount=0.01, freq=20, octaves=2, seed=91)
gx, gy = aniso_noise(scale=(460, 60), octaves=2, gain=0.8, seed=133), aniso_noise(scale=(60, 460), octaves=2, gain=0.8, seed=799)
q    = tile_random(c.id, seed=114).value
fine = fbm(freq=128, octaves=3, gain=0.9, seed=469)
body = mix("#8d7ba3", "#d6c9e2", (0.55 * dome + 0.25 * gx + 0.15 * gy + 0.15 * (crk - 0.4)).clamp()) * (0.95 + 0.08 * q)
material(relief=0.022, tile_size=0.3, base=surface(albedo=body, roughness=0.4 + 0.2 * (1 - dome) + 0.12 * fine, height=rise * dome * (0.85 + 0.15 * q) + 0.2 * crk * dome + 0.025 * (gx + gy)))
