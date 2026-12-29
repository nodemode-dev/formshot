# Waxed pull-up leather, 30 cm across: oily tan hide that turns pale wherever it was bent, creased and thumbed, dark wax between
bends = 0.6        # pale bends and creases
flow = vec2(fbm(freq=2, octaves=3, gain=0.5, seed=2881) - 0.5, fbm(freq=2, octaves=3, gain=0.5, seed=2882) - 0.5)
fold = warp(fbm(freq=3, octaves=3, gain=0.5, mode="ridged", seed=2883), by=flow, amount=0.25)
line = warp(fractures(mode="lines", count=8, strands=2, width=0.006, width_var=0.7, wiggle=0.6, branches=0.7, angle=20, angle_spread=110, rough=0.2, seed=2884).depth, by=flow, amount=0.05)
halo = line.blur(0.012)
gr   = worley(scale=100, bend=0.6, seed=2885).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2886)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2887)
pull = (fold.smoothstep(0.62, 0.88) * 0.8 + 1.6 * halo + 0.8 * line).clamp()
scr  = scratches(count=90, length=(0.02, 0.14), width=0.0011, angle_spread=180, curve=0.5, seed=2889)
hide = mix("#5a3015", "#9c5f2c", 0.55 * soft + 0.25 * gr)
hide = mix(hide, "#d9a566", (pull * bends * (0.6 + 0.6 * soft) + 0.5 * scr * bends).clamp()) * (0.86 + 0.24 * fine)
material(relief=0.01, tile_size=0.3, base=surface(albedo=hide, roughness=0.34 + 0.2 * pull + 0.12 * fine, height=0.3 * soft + 0.25 * fold - 0.25 * line + 0.1 * gr))
