# Weathering steel patina, 50 cm across: the close velvet of settled Corten rust, orange grains over purple-brown, run marks from rain, a chalk scratch
age  = 0.5         # darkness of the patina
soft = fbm(freq=4, octaves=9, gain=0.7, seed=250)
rain = aniso_noise(scale=(46, 3), octaves=5, gain=0.7, seed=257)
run  = trickle((soft * rain * 2).smoothstep(0.5, 0.75).threshold(0.5), length=0.4, spacing=0.012, chance=0.35, width=0.009, seed=264)
gr   = rocks(size=0.006, smallest=0.002, large=0.5, amount=0.8, patchy=0.6, chunky=0.4, rounding=0.6, seed=271)
rg   = tile_random(gr.id, seed=278).value
d    = fine_detail(size=0.015, specks=0.8, pits=0.4, bumps=0.4, seed=285)
pal  = palette(colors=[(0, "#99552d"), (0.35, "#b86e38"), (0.6, "#7a4029"), (0.8, "#5f3630"), (1, "#cf8a4c")], size=0.14, speckle=0.6, seed=292)
dark = (0.9 * (soft - 0.45) + 0.5 * (rain - 0.5) + 0.7 * (age - 0.4) + 0.5 * run.out).clamp()
scr  = scratches(count=7, length=(0.05, 0.3), width=0.002, angle_spread=120, breakup=0.5, seed=299)
material(relief=0.008, tile_size=0.5, base=surface(albedo=mix(mix(pal * (0.55 + 0.55 * d.tone + 0.35 * rg), "#4a2f2c", dark * 0.9), "#d59a68", scr * 0.6), metallic=0, roughness=0.86 + 0.1 * d.tone - 0.14 * dark, height=0.5 * gr.height + 0.25 * d.height + 0.12 * soft))
