# Chalking paint, 80 cm across: sun-dead red vehicle paint gone to pale powder, finger trails and a sleeve wipe showing the old colour
chalk_ = 0.6       # how far the paint has chalked
soft = fbm(freq=4, octaves=9, gain=0.68, seed=324)
wipe = scratches(count=9, bundle_size=30, bundle_width=0.05, fan=2, length=(0.2, 0.45), width=0.006, angle=-30, angle_spread=50, curve=0.8, profile="round", seed=331)
fing = scratches(count=12, bundle_size=4, bundle_width=0.055, fan=3, length=(0.08, 0.25), width=0.014, angle=60, angle_spread=120, curve=0.5, profile="round", seed=338)
rain = aniso_noise(scale=(50, 3), octaves=5, gain=0.7, seed=345)
d    = fine_detail(size=0.02, specks=0.5, pits=0.2, seed=352)
rub  = max(wipe, fing).smoothstep(0.15, 0.6)
pow_ = ((0.55 * soft + 0.35 * rain + 0.25 * d.tone - 0.75 + 0.75 * chalk_).smoothstep(0, 0.5) * (1 - 0.9 * rub)).clamp()
red  = mix("#96282a", "#b43c38", 0.5 * soft + 0.5 * d.tone)
scr  = scratches(count=60, length=(0.02, 0.2), width=0.0012, angle_spread=180, breakup=0.3, seed=359)
material(relief=0.002, tile_size=0.8, base=surface(albedo=mix(mix(red, "#e0c1b8", pow_ * 0.85), "#74201f", scr * 0.5), metallic=0, roughness=0.28 + 0.6 * pow_ + 0.08 * d.tone, height=0.5 + 0.12 * pow_ + 0.12 * d.height - 0.15 * scr))
