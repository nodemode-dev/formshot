# Clay tennis court, 1 m across: crushed brick dust brushed in lines, slide marks, ball prints and a dusting of damp
use_ = 0.5         # how much it has been played on
brush = aniso_noise(scale=(6, 180), octaves=4, gain=0.7, seed=1)
slide = scratches(count=int(30 * use_), bundle_size=8, bundle_width=0.025, length=(0.1, 0.3), width=0.004, angle_spread=60, curve=0.2, profile="round", seed=2)
ball = scatter(count=int(24 * use_), size=0.022, scale=(0.8, 1), softness=1, rough=0.3, seed=3)
grit = fbm(freq=128, octaves=5, gain=1.0, seed=4)
soft = fbm(freq=4, octaves=7, gain=0.63, seed=5)
col  = palette(colors=[(0, "#a34a2a"), (0.5, "#b75c37"), (0.8, "#c8754c"), (1, "#8e3e23")], size=0.12, speckle=0.45, seed=6) * (0.55 + 0.35 * grit + 0.2 * brush + 0.35 * (soft - 0.5) + 0.1)
material(relief=0.006, tile_size=1.0, base=surface(albedo=mix(col, "#8a3c20", max(slide * 0.5, ball.height * 0.4)), roughness=0.95, height=0.5 + 0.18 * brush + 0.16 * grit + 0.12 * soft - 0.3 * slide - 0.35 * ball.height))
