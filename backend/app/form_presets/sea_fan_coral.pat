# Sea fan, 40 cm across: flat purple lace of branching ribs and fine crossbars, blue water behind
open_ = 0.5        # how open the mesh is
flow = vec2(fbm(freq=2, octaves=3, gain=0.45, seed=2121) - 0.5, 0.4 * (fbm(freq=3, octaves=3, gain=0.45, seed=2122) - 0.5))
m1   = warp(worley(scale=48, stretch=2, along="y", jitter=0.9, bend=0.2, seed=2123).border, by=flow, amount=0.18)
m2   = warp(worley(scale=16, stretch=4, along="y", jitter=0.9, bend=0.2, seed=2124).border, by=flow, amount=0.18)
m3   = warp(worley(scale=6, stretch=2, along="y", jitter=1, bend=0.3, seed=2125).border, by=flow, amount=0.18)
w    = 0.3 - 0.2 * open_
net  = (w - m1).smoothstep(0, 0.1)
rib  = (0.13 - m2).smoothstep(0, 0.09)
stem = (0.085 - m3).smoothstep(0, 0.06)
h    = max(max(0.4 * net, 0.68 * rib), stem)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=2126)
wide = fbm(freq=2, octaves=4, gain=0.5, seed=2127)
lace = mix(mix("#7a2f7a", "#b45aa6", 0.6 * fine + 0.3 * h), "#d98ac0", wide.smoothstep(0.5, 0.75) * 0.6)
deep = mix("#1f3a52", "#33647c", wide)
polyp = scatter(count=3000, size=0.0028, scale=(0.5, 1), softness=0.6, seed=2128).height
col  = mix(deep, mix(lace, "#ecd3e2", polyp * 0.6), h.smoothstep(0.05, 0.25))
material(relief=0.035, tile_size=0.4, base=surface(albedo=col, roughness=0.75, height=h + 0.05 * polyp + 0.03 * fine))
