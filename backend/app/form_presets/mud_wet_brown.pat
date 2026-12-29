# Wet mud, 1.5 m across: smeared and shining, small puddles
water = 0.4        # standing water
lump = warp(fbm(freq=6, octaves=7, gain=0.58, seed=1), amount=0.05, freq=4, octaves=3, seed=2)
fib  = fbm(freq=70, octaves=5, gain=0.85, seed=3)
lev  = 0.22 + 0.4 * water
wet  = (lev - lump).smoothstep(-0.02, 0.02)
col  = ramp((0.6 * lump + 0.4 * fib).clamp(), [(0.0, "#3e2d1d"), (0.33, "#4c3826"), (0.67, "#5a4532"), (1.0, "#69523d")])
col  = mix(col, "#3e2d1d", wet)
material(relief=0.035, tile_size=1.5, base=surface(albedo=col, roughness=(mix(0.32 + 0.3 * lump, 0.04, wet)).clamp(), height=max(lump + 0.05 * fib, lev)))
