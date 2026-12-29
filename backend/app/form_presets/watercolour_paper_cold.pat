# Cold-press paper, 15 cm across: heavy cotton paper with a soft tooth
tooth = 0.8        # strength of the paper tooth
a    = fbm(freq=40, octaves=5, gain=0.7, seed=1)
fib  = scratches(count=1500, length=(0.008, 0.05), width=0.0009, angle_spread=180, curve=0.8, seed=2)
fib2 = scratches(count=700, length=(0.006, 0.03), width=0.0011, angle_spread=180, curve=0.8, seed=3)
speck = scatter(count=90, size=0.002, scale=(0.3, 1), rough=0.8, seed=4)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=5)
col  = mix("#dcd8cc", "#ebe8df", (0.45 * a + 0.35 * soft + 0.25 * fib).clamp())
col  = mix(mix(col, "#ebe8df" * 1.08, fib * 0.3), "#dcd8cc" * 0.6, max(fib2 * 0.25, speck * 0.45))
material(relief=0.0009, tile_size=0.15, base=surface(albedo=col, roughness=0.88 + 0.06 * a, height=0.4 + tooth * 0.6 * a + 0.1 * fib))
