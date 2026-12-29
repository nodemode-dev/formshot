# Trodden beach, 1.5 m across: soft dents of many feet
feet  = 0.6        # depth of the footprints
s    = scatter(count=130, size=0.06, scale=(0.4, 1), softness=1, rough=0.4, evenness=0.3, seed=1)
slow = fbm(freq=5, octaves=6, gain=0.58, seed=3)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=4)
tone = (0.35 * slow + 0.45 * sand + 0.2 * (1 - s.height)).clamp()
col  = ramp(tone, [(0.0, "#b5976a"), (0.33, "#c4a77a"), (0.67, "#d0b58a"), (1.0, "#dcc49d")])
material(relief=0.035, tile_size=1.5, base=surface(albedo=col, roughness=0.93, height=0.5 * slow - 0.5 * feet * s.height + 0.5 + 0.03 * sand))
