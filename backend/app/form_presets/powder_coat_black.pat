# Powder coat, 10 cm across: even orange-peel skin in satin black, a rub mark and specks of dust
peel = 0.6         # strength of the orange peel
a    = fbm(freq=40, octaves=2, gain=0.45, seed=1)
b    = worley(scale=60, jitter=1, bend=0.6, seed=2).f1
soft = fbm(freq=4, octaves=6, gain=0.62, seed=3)
fine = fbm(freq=128, octaves=3, gain=0.9, seed=4)
rub  = soft.smoothstep(0.58, 0.75)
dust = scatter(count=60, size=0.003, scale=(0.3, 1), shape="line", aspect=0.15, seed=5)
col  = mix("#28292b", "#3b3c3f", 0.5 * fine + 0.5 * soft)
material(relief=0.0035, tile_size=0.1, base=surface(albedo=mix(col, "#77777a", 0.15 * rub + 0.6 * dust), roughness=0.42 + 0.1 * fine - 0.1 * rub, height=peel * (0.6 * a + 0.4 * (1 - b))))
