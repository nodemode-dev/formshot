# Rainbow-toned silver, 10 cm across: old silver toned by sulphur in thin films, straw, rose, violet and blue drifting in from the edges, fine scratches
tone_ = 0.5        # how far the toning has gone
soft = warp(fbm(freq=3, octaves=5, gain=0.5, seed=480), amount=0.08, freq=3, octaves=3, seed=487).auto_levels()
fine = fbm(freq=30, octaves=6, gain=0.7, seed=494)
film = (soft * 0.75 + 0.08 * fine + 0.5 * tone_ - 0.12).clamp()
scr  = scratches(count=420, length=(0.02, 0.16), width=0.0007, angle_spread=180, curve=0.3, seed=501)
spot = scatter(count=60, size=0.006, scale=(0.2, 1), softness=1, rough=0.8, outline="natural", seed=508)
col  = ramp(film, [(0, "#e8e6e0"), (0.2, "#e9d9a6"), (0.36, "#dcae78"), (0.48, "#c98a98"), (0.58, "#a383bd"), (0.7, "#7f98cf"), (0.82, "#8cc0c4"), (0.93, "#b9c68e"), (1, "#c7a07c")])
black = (spot.height * 1.4).clamp()
material(relief=0.0012, tile_size=0.1, base=surface(albedo=mix(mix(col, "#efeee9", scr * 0.6), "#827a78", black * 0.8), metallic=1, roughness=0.12 + 0.12 * film + 0.06 * fine + 0.3 * black, height=0.6 - 0.25 * scr + 0.05 * fine - 0.1 * black))
