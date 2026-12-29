# Toad skin, 12 cm across: round warts of every size on wet olive hide, rust tips, pale throat blotches
wet  = 0.6         # slime on the skin
big  = scatter(count=80, size=0.03, scale=(0.35, 1), evenness=0.6, softness=1, rough=0.3, seed=1)
mid  = scatter(count=420, size=0.012, scale=(0.4, 1), evenness=0.6, softness=1, rough=0.3, seed=2)
peb  = worley(scale=90, bend=0.5, seed=3)
grain = (1 - peb.f1).clamp()
h    = max(big.height, 0.5 * mid.height)
blot = fbm(freq=5, octaves=7, gain=0.62, seed=4)
hide = ramp(blot, [(0.25, "#33361f"), (0.45, "#5a5a34"), (0.62, "#7d764a"), (0.8, "#a59b70")]) * (0.7 + 0.5 * grain)
col  = mix(hide, "#9a4f2b", h.smoothstep(0.55, 0.95) * 0.7)
sheen = fbm(freq=8, octaves=5, gain=0.6, seed=5).smoothstep(0.35, 0.65) * wet
material(relief=0.03, tile_size=0.12, base=surface(albedo=col, roughness=0.62 - 0.45 * sheen, height=0.2 + 0.65 * h + 0.12 * grain + 0.1 * blot))
