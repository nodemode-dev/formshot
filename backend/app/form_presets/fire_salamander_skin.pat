# Fire salamander skin, 6 cm across: lacquer black skin splashed with egg-yolk yellow, rows of open pores, soft ribs
yellow = 0.45      # share of yellow
flow = vec2(fbm(freq=5, octaves=3, gain=0.5, seed=1661) - 0.5, fbm(freq=5, octaves=3, gain=0.5, seed=1662) - 0.5)
z    = warp(fbm(freq=3, octaves=2, gain=0.4, seed=1663), by=flow, amount=0.12)
rib  = warp(waves(shape="sine", freq=(0, 5)), amount=0.03, freq=3, seed=1664)
pore = scatter(count=170, evenness=0.65, size=0.007, scale=(0.4, 1), softness=1, seed=1665).height
fine = fbm(freq=80, octaves=5, gain=0.8, seed=1666)
soft = fbm(freq=10, octaves=5, gain=0.6, seed=1667)
yel  = (z - 0.7 + 0.3 * yellow).smoothstep(0, 0.018)
col  = mix(mix("#232226", "#3d3b42", 0.5 * fine + 0.4 * soft), mix("#e2a213", "#f3cf3a", 0.6 * soft + 0.4 * fine), yel)
material(relief=0.028, tile_size=0.06, base=surface(albedo=mix(col, "#1f1d1d", pore * 0.75), roughness=0.14 + 0.14 * fine, height=0.5 * rib.pow(0.6) + 0.18 * soft - 0.2 * pore + 0.05 * yel))
