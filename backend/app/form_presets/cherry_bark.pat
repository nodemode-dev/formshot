# Cherry bark, 40 cm across: glossy red-brown skin ringed with rough pale breathing lines
lines = 0.5        # number of breathing lines
t    = scatter(count=int(520 * lines) + 20, shape="line", size=0.1, aspect=0.14, scale=(0.3, 1), angle=0, angle_spread=4, rough=0.4, softness=0.8, seed=1)
sk   = aniso_noise(scale=(5, 60), octaves=5, gain=0.62, seed=2)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=3)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=4)
on   = t.height.smoothstep(0.05, 0.25)
col  = mix("#42211b", "#7f4636", 0.5 * sk + 0.5 * soft)
col  = mix(col, "#a39388", soft.smoothstep(0.55, 0.8) * 0.4)
material(relief=0.007, tile_size=0.4, base=surface(albedo=mix(col, mix("#7d5b45", "#b3917a", fine), on), roughness=mix(0.32 + 0.2 * soft, 0.9, on), height=0.3 * sk + 0.2 * soft + on * (0.35 + 0.2 * fine)))
