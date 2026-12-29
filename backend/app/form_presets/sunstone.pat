# Sunstone, 5 cm across: peach-orange clear feldspar full of tiny copper plates that glint in sheets, all lying the same way

glitter = 0.6      # how many copper plates
cloud = warp(fbm(freq=3, octaves=6, gain=0.55, seed=3221), amount=0.06, freq=4, seed=3222)
sheet = warp(aniso_noise(scale=(5, 14), octaves=3, gain=0.55, seed=3223), amount=0.05, freq=3, seed=3224)
a = scatter(density=sheet.smoothstep(0.62 - 0.4 * glitter, 0.8 - 0.3 * glitter), count=900, shape="chip", size=0.012, scale=(0.25, 1), profile="flat", value=(0.3, 1), seed=3225)
b = scatter(count=2600, shape="chip", size=0.0045, scale=(0.3, 1), profile="flat", value=(0.2, 1), seed=3226)
ra, rb = tile_random(a.id, seed=3227).value, tile_random(b.id, seed=3228).value
d = fine_detail(size=0.02, specks=0.25, pits=0.02, seed=3229)
crack = fractures(mode="lines", count=3, angle=30, angle_spread=40, width=0.002, wiggle=0.2, branches=0.6, rough=0.2, seed=3230).depth
body = ramp(cloud, [(0.28, "#b9552c"), (0.45, "#d98549"), (0.6, "#eab27c"), (0.78, "#f0d6b4")])
pa, pb = (a.height > 0.05) * 1.0, (b.height > 0.05) * (rb > 0.75 - 0.5 * glitter)
on = max(pa, pb * 1.0)
plate = mix("#c2602f", "#f0b06a", mix(rb, ra, pa))
stone = mix(mix(body, "#f0dcc4", 0.6 * crack), plate, on) * (0.8 + 0.4 * d.tone)
material(relief=0.0004, tile_size=0.05, base=surface(albedo=stone, roughness=mix(0.08, 0.16 + 0.1 * ra, on), height=0.5 + 0.05 * d.height, metallic=on))
