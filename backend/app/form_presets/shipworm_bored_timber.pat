# Shipworm-bored timber, 40 cm across: harbour pile riddled with finger-wide round tunnels, some cut lengthwise, chalky linings, grey salt wood
holes = 0.55  # how many tunnels
salt  = 0.4  # white salt and lime
a    = scatter(count=int(60 + 330 * holes), shape="disc", size=0.022, scale=(0.4, 1), evenness=0.45, outline="natural", rough=0.2, profile="dome", seed=7788)
b    = scatter(count=int(10 + 60 * holes), shape="line", size=0.13, scale=(0.4, 1), aspect=0.13, angle=80, angle_spread=60, profile="dome", rough=0.7, seed=3998)
hole = a.height.smoothstep(0.08, 0.35)
run  = b.height.smoothstep(0.08, 0.4)
pit  = max(hole, 0.6 * run)
lime = (max(a.height, b.height).smoothstep(0.0, 0.1) * (1 - pit.smoothstep(0.35, 0.8))) * (pit + 0.2).smoothstep(0.1, 0.4)
w    = wood_grain(ring_scale=8, ring_warp=0.3, fiber_scale=200, fiber_strength=1, splinters=0.9, knots=0.05, checks=0.6, direction="y", seed=6656)
d    = fine_detail(size=0.025, specks=0.45, pits=0.4, seed=7161)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=4499)
wood = ramp(w.grain, [(0, "#4f463c"), (0.5, "#7d7264"), (1, "#a89c8b")]) * (0.65 + 0.6 * d.tone)
wood = mix(wood, "#c9c4b6", (soft.smoothstep(0.45, 0.75) * salt * d.tint * 1.6).clamp())
wood = mix(mix(wood, "#dcd6c6", (lime * (0.4 + salt)).clamp()), "#231d18", hole.smoothstep(0.5, 1) * 0.9)
material(relief=0.035, tile_size=0.4, base=surface(albedo=mix(wood, "#4a3f35", run * 0.55 * (1 - lime)), roughness=0.9, height=0.85 + 0.1 * w.height * (1 - pit) - 0.7 * pit + 0.05 * lime))
