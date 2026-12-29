# American sycamore bark, 1 m across: bone-white upper trunk with brown jigsaw crumbs of old bark still clinging on, thicker towards one side

old  = 0.45        # how much brown bark is left
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
soft = fbm(freq=2, octaves=4, gain=0.5, seed=551)
c    = colonies(density=soft.smoothstep(0.25, 0.75), size=0.075, levels=3, amount=0.35 + 0.6 * old, lobes=0.9, edge=0.35, rim_width=0.005, texture="cracked", grain=0.03, stretch=2, direction="y", follow=0.3, seed=552)
t    = colonies(size=0.2, levels=2, amount=0.5, lobes=0.8, edge=0.2, texture="smooth", stretch=2, direction="y", seed=553)
r    = tile_random(c.id, seed=554).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, cracks=0.15, seed=555)
bone = mix(mix("#d8d6c8", "#ecebe0", d.tint), mix("#b9bfa2", "#cfd2b9", d.tint), t.mask * 0.8) * (0.72 + 0.45 * d.tone)
brown = ramp(0.7 * r + 0.3 * c.interior, [(0, "#6a5544"), (0.5, "#8c745e"), (1, "#a8937c")]) * (0.5 + 0.75 * d.tone)
col  = mix(mix(bone, brown, c.mask), "#54422f", c.rim * c.mask * 0.5)
material(relief=0.009 * (0.5 + depth), tile_size=1.0, base=surface(albedo=col, roughness=mix(0.58, 0.86, c.mask), height=0.3 + 0.2 * soft - 0.08 * t.mask + c.mask * (0.3 + 0.25 * c.height) + 0.06 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
