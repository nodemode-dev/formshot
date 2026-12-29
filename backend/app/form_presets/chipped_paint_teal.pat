# Chipped steel paint, 80 cm across: paint knocked off to primer and bare steel
chips = 0.4        # how much paint is gone
soft = fbm(freq=4, octaves=8, gain=0.66, seed=1)
mark = soft.smoothstep(0.5, 0.75) * 0.3
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=2)
k    = peel_off(density=1 - soft, amount=0.05 + 0.4 * chips, size=0.05, rough=0.8, seed=3)
x    = scratches(count=220, length=(0.02, 0.2), width=0.0012, angle_spread=180, curve=0.2, seed=4)
bare = max(k.gone, x * (chips * 1.5).clamp() * 0.9)
rim  = (bare.blur(0.006) * 2).clamp()
col  = mix("#2a6a6c", "#3f8283", (0.5 * soft + 0.5 * d.tone)) * (0.8 + 0.35 * d.tone)
col  = mix(col, "#7d7468", rim.smoothstep(0.2, 0.6) * 0.8)
rust = fbm(freq=30, octaves=6, gain=0.75, seed=5).smoothstep(0.45, 0.62)
steel = bare.threshold(0.5)
col  = mix(col, mix("#8d8f91", "#a9abad", d.tone), steel)
ox   = (steel * rust).threshold(0.5)
col  = mix(col, mix("#6a3a20", "#9a5c35", d.tone), ox)
material(relief=0.0035, tile_size=0.8, base=surface(albedo=col, metallic=steel * (1 - ox), roughness=(mix(0.36 + 0.12 * d.tone + 0.2 * mark, 0.44 + 0.4 * ox, steel)).clamp(), height=0.6 - 0.35 * bare + 0.08 * d.height + 0.06 * soft))
