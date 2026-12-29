# Seasoned cast iron, 25 cm across: sand-cast bumps under black baked oil, rust breathing through in places
rust = 0.25        # rust through the seasoning
grit = worley(scale=110, bend=0.6, seed=1)
bump = (1 - grit.f1).clamp()
soft = fbm(freq=6, octaves=8, gain=0.68, seed=2)
pit  = scatter(count=240, size=0.004, scale=(0.3, 1), softness=1, seed=3)
red  = (soft - 0.78 + 0.4 * rust).smoothstep(0, 0.1) * fbm(freq=50, octaves=5, gain=0.8, seed=4).smoothstep(0.35, 0.6)
black = mix("#232222", "#3f3c3a", 0.5 * bump + 0.5 * soft)
ox   = mix("#5b2f1b", "#9a5a30", fbm(freq=70, octaves=4, gain=0.8, seed=5))
material(relief=0.006, tile_size=0.25, base=surface(albedo=mix(black, ox, red * 0.85), roughness=0.42 + 0.14 * bump + 0.35 * red, height=0.45 * bump + 0.35 * soft - 0.25 * pit))
