# Leopard print plush, 40 cm across: broken brown rings on tawny gold, short dense pile
pile  = 0.5        # height of the pile
w    = worley(scale=13, bend=0.6, seed=1)
n1   = fbm(freq=20, octaves=4, gain=0.6, seed=2)
ring = (0.13 - abs(w.f1 - 0.42 + 0.35 * (n1 - 0.5))).smoothstep(0, 0.03) * fbm(freq=14, octaves=2, gain=0.5, seed=3).smoothstep(0.36, 0.44)
fill = (0.34 - w.f1).smoothstep(0, 0.05)
col  = mix(mix("#c99a58", "#a06a30", fill * 0.7), "#3a2820", ring)
hair = aniso_noise(scale=(130, 60), octaves=4, gain=0.85, seed=6)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=7)
lie  = fbm(freq=5, octaves=5, gain=0.55, seed=8)
material(relief=0.01, tile_size=0.4, base=surface(albedo=col * (0.55 + 0.35 * hair + 0.3 * nap + 0.15 * lie), roughness=0.84, height=pile * (0.6 * hair + 0.35 * nap) + 0.3 * lie))
