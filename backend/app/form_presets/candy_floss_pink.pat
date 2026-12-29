# Candy floss, 20 cm across: pink cotton candy in fluffy wisps, spun sugar threads pulled every way over soft lumps
spun = 0.5         # how stringy it is
depth = 0.5        # depth of the relief
lump = warp(fbm(freq=5, octaves=4, gain=0.55, mode="billow", seed=39), amount=0.08, freq=3, octaves=3, seed=50)
a    = scratches(count=2200, length=(0.06, 0.24), width=0.0022, angle_spread=180, curve=1.0, seed=57)
b    = scratches(count=2600, length=(0.03, 0.14), width=0.0014, angle_spread=180, curve=1.0, seed=66)
wisp = warp(aniso_noise(scale=(7, 46), octaves=5, gain=0.72, seed=74), amount=0.16, freq=3, octaves=4, seed=85)
h    = 0.55 * lump + 0.3 * wisp + spun * (0.16 * a + 0.1 * b)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=92)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=101)
material(relief=0.06, tile_size=0.2, base=surface(albedo=ramp(0.5 * h + 0.3 * wisp + 0.3 * a * spun + 0.1 * soft, [(0.1, "#d0557f"), (0.4, "#e98bab"), (0.65, "#f3b7cb"), (0.95, "#f0dfe4")]),
    roughness=0.72 + 0.15 * fine, height=(h) * (0.4 + 1.2 * depth)))
