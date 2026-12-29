# White cracked ice, 1.5 m across: a net of white cracks
snow  = 0.3        # snow on the ice
k    = fractures(mode="network", scale=6, width=0.006, width_var=0.8, wiggle=0.4, branches=0.9, rough=0.4, seed=1)
k2   = fractures(mode="network", scale=17, width=0.002, wiggle=0.4, branches=0.6, seed=2)
veil = fbm(freq=10, octaves=8, gain=0.68, seed=3)
line = max(k.depth.smoothstep(0.1, 0.5), 0.6 * k2.depth.smoothstep(0.2, 0.6))
pow_ = (veil - 0.75 + 0.4 * snow).smoothstep(0, 0.1)
col  = mix(ramp(veil, [(0.0, "#a4bcc6"), (0.33, "#bcd0d8"), (0.67, "#d0e0e6"), (1.0, "#e4eef1")]), "#f1f5f6", max(line * 0.85, pow_))
material(relief=0.008, tile_size=1.5, base=surface(albedo=col, roughness=(mix(0.08 + 0.3 * line, 0.75, pow_)).clamp(), height=0.5 + 0.12 * veil - 0.2 * line + 0.2 * pow_))
