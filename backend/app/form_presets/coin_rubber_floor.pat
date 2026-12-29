# Studded rubber floor, 50 cm across: low round coins with a softened rim, dust round every stud, heel scuffs
dust = 0.45        # dust and grit
s    = shape(shape="disc", size=(0.74, 0.74))
coin = repeat((-s.sdf).smoothstep(0, 0.07), count=12)
ringd = repeat((0.07 - abs(s.sdf - 0.05)).smoothstep(0, 0.07), count=12)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=1)
d    = fine_detail(size=0.02, specks=0.35, pits=0.15, seed=2)
scr  = scratches(count=140, length=(0.02, 0.1), width=0.0014, angle_spread=180, curve=0.4, breakup=0.3, seed=3)
dirt = max(ringd * 0.8, (1 - coin) * 0.35) * soft.smoothstep(0.3, 0.6) * dust * 1.6
col  = mix("#2c2e31", "#45484c", 0.6 * d.tone + 0.4 * soft)
material(relief=0.0055, tile_size=0.5, base=surface(albedo=mix(mix(col, "#8f8575", dirt.clamp()), "#76787a", scr * coin * 0.5), roughness=0.62 + 0.2 * dirt.clamp() - 0.12 * coin, height=0.9 * coin + 0.05 * d.height))
