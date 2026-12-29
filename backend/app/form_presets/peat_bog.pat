# Peat bog, 1.5 m across: fibrous black peat, brown water
water = 0.4        # standing water
lump = warp(fbm(freq=6, octaves=7, gain=0.58, seed=1), amount=0.05, freq=4, octaves=3, seed=2)
fib  = fbm(freq=70, octaves=5, gain=0.85, seed=3)
lev  = 0.22 + 0.4 * water
wet  = (lev - lump).smoothstep(-0.02, 0.02)
col  = ramp((0.6 * lump + 0.4 * fib).clamp(), [(0.0, "#1f1711"), (0.33, "#2a1f18"), (0.67, "#372a21"), (1.0, "#46372c")])
col  = mix(col, "#1f1711", wet)
material(relief=0.035, tile_size=1.5, base=surface(albedo=col, roughness=(mix(0.32 + 0.3 * lump, 0.04, wet)).clamp(), height=max(lump + 0.05 * fib, lev)))
