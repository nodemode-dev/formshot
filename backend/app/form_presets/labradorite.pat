# Labradorite, 15 cm across: dull grey stone that suddenly burns: large panes of peacock blue, green and gold, crossed by dark cleavage lines

flash = 0.65       # how much of it flashes
flow = vec2(fbm(freq=2, octaves=4, gain=0.5, seed=3201) - 0.5, fbm(freq=2, octaves=4, gain=0.5, seed=3202) - 0.5)
zone = warp(fbm(freq=2, octaves=3, gain=0.4, seed=3204), by=flow, amount=0.2).auto_levels()
w = worley(scale=3, bend=0.3, seed=3203)
own = tile_random(w.id, seed=3205).value
lines = aniso_noise(scale=(90, 5), octaves=3, gain=0.6, seed=3206)
cleave = fractures(mode="lines", count=6, angle=63, angle_spread=8, width=0.0022, width_var=0.8, wiggle=0.05, branches=0.4, reach=0.05, rough=0.2, seed=3207).depth
cross = fractures(mode="lines", count=4, angle=-20, angle_spread=30, width=0.0022, width_var=0.9, wiggle=0.1, branches=0.3, rough=0.2, seed=3208).depth
d = fine_detail(size=0.015, specks=0.3, pits=0.04, seed=3209)
step_ = 0.5 + 0.5 * sin(6.2832 * 7 * gradient(freq=(1, 1), phase=0.1))
hue = ramp(fract(1.1 * zone + 0.35 * own), [(0, "#27508f"), (0.3, "#2f7fc0"), (0.5, "#2f9fb0"), (0.66, "#5fb08a"), (0.78, "#c9b04a"), (0.86, "#6f8f9a"), (1, "#27508f")])
lit = ((zone * 0.6 + 0.5 * own - 0.75 + 0.6 * flash).smoothstep(0, 0.14) * (0.75 + 0.35 * lines) * (0.85 + 0.15 * step_)).clamp()
grey = mix("#34383b", "#5d6464", 0.6 * lines + 0.4 * d.tint)
stone = mix(grey, hue, 0.92 * lit)
stone = mix(stone, "#1f2122", 0.75 * max(cleave, 0.7 * cross)) * (0.8 + 0.4 * d.tone)
material(relief=0.0004, tile_size=0.15, base=surface(albedo=stone, roughness=0.16 - 0.08 * lit + 0.05 * d.tone, height=0.5 + 0.06 * d.height, emissive=hue * lit * 0.04))
