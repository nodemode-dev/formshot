# Cork oak bark, 40 cm across: virgin cork: thick, light, deeply cratered, grey crust over a warm crumbling honey-brown body

crust = 0.6        # grey crust on the crowns
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
a    = worley(scale=6, stretch=2, along="y", bend=0.9, seed=481)
b    = worley(scale=15, bend=0.9, seed=482)
flow = vec2(fbm(freq=6, octaves=5, gain=0.65, seed=483) - 0.5, fbm(freq=6, octaves=5, gain=0.65, seed=484) - 0.5)
big  = warp(a.border, by=flow, amount=0.09).smoothstep(0.0, 0.42)
mid  = warp(b.border, by=flow, amount=0.07).smoothstep(0.0, 0.3)
hole = scatter(count=230, shape="disc", size=0.022, scale=(0.2, 1), profile="dome", outline="natural", rough=1, seed=485)
d    = fine_detail(size=0.04, specks=0.5, pits=0.8, cracks=0.4, seed=486)
h    = big.pow(0.7) * (0.6 + 0.4 * mid) * (0.8 + 0.3 * fbm(freq=9, octaves=6, gain=0.7, seed=487)) - 0.22 * hole.height * big
warm = mix("#8a5c38", "#c0925f", d.tint)
grey = palette(colors=[(0, "#9a9284"), (0.5, "#b3ab9b"), (1, "#7f7869")], size=0.05, seed=488)
col  = mix(warm, grey, (h.smoothstep(0.42, 0.7) * crust * 1.5).clamp()) * (0.42 + 0.3 * h + 0.6 * d.tone)
material(relief=0.075 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix("#33231a", col, h.smoothstep(0.02, 0.25)), roughness=0.95, height=h + 0.1 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
