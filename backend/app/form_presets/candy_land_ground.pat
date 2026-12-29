# Candy land ground, 60 cm across: poured pink icing with lumps of gumdrop, striped mints and sugar pearls set in
sugar = 0.5        # sugar on the gumdrops
f    = warp(fbm(freq=3, octaves=2, gain=0.4, seed=801), amount=0.08, freq=4, octaves=1, seed=802)
g    = scatter(count=26, size=0.075, scale=(0.6, 1), evenness=0.45, softness=1, outline="clean", seed=803)
m    = scatter(count=34, size=0.05, scale=(0.8, 1), evenness=0.45, softness=0.35, outline="clean", seed=804)
p    = scatter(count=420, size=0.009, scale=(0.5, 1), softness=1, outline="clean", evenness=0.3, seed=805)
@pixel(units=1, out="stripe")
def mint(x, y):
    u, v = m.uv.x - 0.5, m.uv.y - 0.5
    a = atan2(v, u) / 6.2832 * 6 + 1.6 * hypot(u, v)
    return smoothstep(abs(a - floor(a) - 0.5), 0.26, 0.23)
gm   = g.height.smoothstep(0.03, 0.08)
mm   = (m.height.smoothstep(0.1, 0.2)) * (1 - gm)
pm   = p.height.smoothstep(0.1, 0.25) * (1 - gm) * (1 - mm)
ic   = f.smoothstep(0.42, 0.44)
fine = fbm(freq=9, octaves=4, seed=806)
gr   = worley(scale=150, seed=807)
gs   = (tile_random(gr.id, seed=808).value - 1 + 0.7 * sugar).smoothstep(0, 0.05) * gm
ice  = mix("#e79ab4", mix("#f0c0cc", "#f0d2d6", fine), ic)
gc   = ramp(tile_random(g.id, seed=809).value, [(0, "#e8453f"), (0.22, "#f2a52a"), (0.44, "#6fbf4a"), (0.64, "#8f5fc4"), (0.84, "#3fa4d0")], interpolation="constant") * (0.6 + 0.55 * g.height)
mc   = mix("#efebe4", ramp(tile_random(m.id, seed=810).value, [(0, "#d83a48"), (0.55, "#3f9f7c")], interpolation="constant"), mint().stripe)
pc   = ramp(tile_random(p.id, seed=811).value, [(0, "#f0ece2"), (0.4, "#f3d568"), (0.7, "#8fd0e4")], interpolation="constant")
col  = mix(mix(mix(ice, pc, pm), mc, mm), mix(gc, "#f0ece8", gs * 0.75), gm)
material(relief=0.06, tile_size=0.6, base=surface(albedo=col, roughness=0.18 + 0.1 * fine + 0.35 * gs, height=0.18 + 0.16 * ic + 0.06 * fine + 0.1 * p.height * pm + 0.26 * m.height.smoothstep(0, 0.5) * mm + gm * (0.12 + 0.5 * g.height.pow(0.6)) + 0.02 * gs))
