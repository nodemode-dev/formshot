# Boulder opal, 10 cm across: rust-brown ironstone split by winding seams and pools of blue-green opal that flashes from within

opal = 0.5         # how much opal runs through it
flow = vec2(fbm(freq=3, octaves=5, gain=0.5, seed=2341) - 0.5, fbm(freq=3, octaves=5, gain=0.5, seed=2342) - 0.5)
seam = warp(aniso_noise(scale=(2, 8), octaves=3, gain=0.5, seed=2343), by=flow, amount=0.3)
net = warp(fbm(freq=6, octaves=4, gain=0.5, mode="ridged", seed=2344), by=flow, amount=0.12)
g = max(1 - abs(seam - 0.5) * 9, (net - 0.7) * 3)
on = (g - 0.85 + 0.7 * opal).smoothstep(0, 0.08)
d = fine_detail(size=0.02, specks=0.5, pits=0.15, seed=2345)
cloud = fbm(freq=9, octaves=7, gain=0.64, seed=2346)
play = fract(1.8 * warp(fbm(freq=6, octaves=3, gain=0.5, seed=2347), amount=0.06, freq=8, seed=2348) * 2 + 0.2 * cloud)
hue = ramp(play, [(0, "#2458c4"), (0.2, "#1fa0c4"), (0.4, "#2fc08a"), (0.55, "#a5d84a"), (0.68, "#e8a838"), (0.8, "#d0507a"), (0.9, "#5a4ac8"), (1, "#2458c4")])
iron = ramp(cloud, [(0.25, "#3f241a"), (0.45, "#6d3f28"), (0.65, "#9c6238"), (0.8, "#54301f")])
hem = (g - 0.85 + 0.7 * opal + 0.12).smoothstep(0, 0.1) * (1 - on)
stone = mix(mix(iron, "#c98f55", 0.55 * hem), hue, on * 0.95) * (0.74 + 0.52 * d.tone)
material(relief=0.004, tile_size=0.1, base=surface(albedo=stone, roughness=mix(0.42, 0.05, on) + 0.1 * d.tone, height=0.5 + 0.12 * d.height * (1 - on) + 0.06 * on, emissive=hue * on * 0.06))
