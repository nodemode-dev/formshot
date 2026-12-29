# Ammolite, 8 cm across: fossil shell gone to gem: cracked plates glowing red, orange and green like stained glass, dark seams between

cracks = 0.45      # width of the cracks
a = worley(scale=9, bend=0.25, seed=3741)
b = worley(scale=24, bend=0.2, seed=3742)
own, two = tile_random(a.id, seed=3743).value, tile_random(b.id, seed=3744).value
rib = warp(waves(shape="sine", freq=(1, 3)), amount=0.05, freq=2, seed=3745)
film = warp(fbm(freq=3, octaves=4, gain=0.5, seed=3746), amount=0.05, freq=5, seed=3747).auto_levels()
d = fine_detail(size=0.02, specks=0.25, pits=0.04, seed=3748)
grain_ = fbm(freq=50, octaves=5, gain=0.72, seed=3749)
t = 0.62 * film + 0.22 * own + 0.1 * two + 0.16 * rib + 0.08 * (grain_ - 0.5)
hue = ramp(t, [(0.12, "#5a3fa0"), (0.24, "#2a7ab0"), (0.36, "#2fa86a"), (0.48, "#9fc93f"), (0.58, "#e8c23a"), (0.68, "#e8862c"), (0.8, "#d63f2a"), (0.95, "#9c2438")])
wide = 0.01 + 0.09 * cracks
line = max((wide - a.border).smoothstep(0, 0.02), 0.8 * (wide * 1.1 - b.border).smoothstep(0, 0.03) * (own > 0.35))
gone = (0.1 - two) > 0
dark_ = mix("#2c2420", "#5a4a3c", d.tint)
stone = mix(hue * (0.72 + 0.4 * grain_ + 0.2 * two), dark_, max(line, gone * 1.0)) * (0.84 + 0.32 * d.tone)
off = max(line, gone * 1.0)
material(relief=0.006, tile_size=0.08, base=surface(albedo=stone, roughness=0.1 + 0.08 * d.tone + 0.35 * off, height=0.5 + 0.1 * rib + 0.06 * two - 0.2 * off + 0.04 * d.height, emissive=hue * (1 - off) * 0.04))
