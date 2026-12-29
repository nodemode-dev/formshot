# Corrugated cardboard, 30 cm across: brown kraft face with the flutes showing through, fibres, a crease and a scuffed ink stripe
flute = 0.5        # how clearly the flutes show
wave = waves(shape="sine", freq=(48, 0))
fib  = scratches(count=5000, length=(0.004, 0.02), width=0.0009, angle_spread=180, curve=0.5, seed=1)
fib2 = scratches(count=2500, length=(0.004, 0.016), width=0.0009, angle_spread=180, curve=0.5, seed=2)
soft = fbm(freq=6, octaves=8, gain=0.67, seed=3)
fine = fbm(freq=128, octaves=5, gain=1.0, seed=4)
fold = (0.012 - abs(tiles(count=(1, 1), gap=0, bevel=0, align="edge").uv.y - 0.62)).smoothstep(0, 0.012)
col  = mix("#a37c50", "#c9a273", 0.35 * soft + 0.45 * fine + 0.2 * wave)
col  = mix(mix(col, "#e0c199", fib * 0.35), "#7d5a36", max(fib2 * 0.4, fold * 0.35))
material(relief=0.0035, tile_size=0.3, base=surface(albedo=col, roughness=0.88, height=flute * 0.6 * wave + 0.15 * soft + 0.08 * fine + 0.06 * fib - 0.5 * fold))
