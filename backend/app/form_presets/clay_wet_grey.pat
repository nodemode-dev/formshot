# Wet clay, 1.5 m across: slick grey clay pushed into folds
water = 0.4        # standing water
lump = warp(fbm(freq=4, octaves=6, gain=0.5, mode="ridged", seed=19), amount=0.05, freq=4, octaves=3, seed=20)
fib  = fbm(freq=70, octaves=5, gain=0.85, seed=21)
lev  = 0.22 + 0.4 * water
wet  = (lev - lump).smoothstep(-0.02, 0.02)
col  = ramp((0.6 * lump + 0.4 * fib).clamp(), [(0.0, "#615d56"), (0.33, "#6f6b63"), (0.67, "#7d7971"), (1.0, "#8b877f")])
col  = mix(col, "#615d56", wet)
material(relief=0.035, tile_size=1.5, base=surface(albedo=col, roughness=(mix(0.32 + 0.3 * lump, 0.04, wet)).clamp(), height=max(lump + 0.05 * fib, lev)))
