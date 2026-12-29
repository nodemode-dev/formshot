# Dragged strie glaze, 60 cm across: a dry brush pulled straight down through wet glaze, hundreds of uneven streaks of sage over straw
contrast = 0.55    # strength of the streaks
a    = aniso_noise(scale=(256, 2), octaves=3, gain=0.8, seed=209)
b    = aniso_noise(scale=(60, 3), octaves=4, gain=0.7, seed=216)
c    = aniso_noise(scale=(17, 2), octaves=3, gain=0.6, seed=223)
v    = (0.4 * a + 0.4 * b + 0.35 * c - 0.05).auto_levels()
wob  = warp(v, amount=0.004, freq=5, octaves=2, seed=230)
stop_ = scratches(count=70, length=(0.05, 0.25), width=0.004, angle=90, angle_spread=2, breakup=0.3, seed=237)
d    = fine_detail(size=0.02, specks=0.2, pits=0.1, seed=244)
t    = (0.5 + (wob - 0.5) * (0.5 + contrast) + 0.25 * stop_).clamp()
material(relief=0.0012, tile_size=0.6, base=surface(albedo=mix(mix("#5d7a62", "#7f9a7d", d.tone), "#ddd3a4", t), metallic=0, roughness=0.34 + 0.14 * (1 - t) + 0.08 * d.tone, height=0.5 + 0.3 * (1 - wob) + 0.05 * d.height))
