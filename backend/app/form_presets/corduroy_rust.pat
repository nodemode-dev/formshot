# Rust corduroy, 15 cm across: round cut-pile wales, bald at the crowns, dark channels between
worn = 0.35        # pile rubbed away on the crowns
wale = 26          # number of ribs (10 to 60)
rib  = waves(shape="sine", freq=(wale, 0))
bend = warp(rib, amount=0.0025, freq=9, octaves=4, seed=1)
pile_ = aniso_noise(scale=(200, 120), octaves=4, gain=0.85, seed=2)
row  = waves(shape="sine", freq=(0, 60))
soft = fbm(freq=4, octaves=7, gain=0.65, seed=3)
h    = bend.pow(0.6)
bald = h.smoothstep(0.8, 1) * soft.smoothstep(0.5, 0.7) * worn
cloth = mix("#3f1a0e", "#b0603a", 0.62 * h * (0.7 + 0.6 * pile_) + 0.14 * soft + 0.05 * row)
material(relief=0.014, tile_size=0.15, base=surface(albedo=mix(cloth, "#c58d68", bald * 0.7), roughness=0.92 - 0.12 * bald, height=0.85 * h + 0.12 * pile_ + 0.03 * row * (1 - h)))
