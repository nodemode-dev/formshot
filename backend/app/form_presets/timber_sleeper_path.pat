# Sleeper path, 1.8 m across: railway sleepers with gravel between, tarred, cracked and silvering
moss  = 0.3        # moss in the joints
worn  = 0.5        # polish by feet and wheels
t    = planks(count=(1, 6), joints=False, gap=0.03, bevel=0.012, height_var=0.3, wear=0.9, seed=1)
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.55, pits=0.35, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
lump = fbm(freq=26, octaves=5, gain=0.6, seed=6)
face = t.height.smoothstep(0.06, 0.35)
stone = ramp(r, [(0.0, "#3c3027"), (0.33, "#4d3f33"), (0.67, "#2f261f"), (1.0, "#5f4f41")]) * (0.5 + d.tone)
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=8, fiber_scale=180, fiber_strength=0.9, knots=0.2, checks=0.7, seed=7)
stone = mix(stone * (0.6 + 0.7 * w.grain), "#14100d", w.checks * 0.8)
grow = (soft - 0.72 + 0.45 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=100, octaves=5, gain=0.95, seed=8)
sand = mix(mix("#6b6152", "#9d917b", d.tint), mix("#3b4a1c", "#86993f", fuzz), grow)
walk = fbm(freq=3, octaves=6, gain=0.6, seed=9).smoothstep(0.35, 0.65) * worn
material(relief=0.028, tile_size=1.8, base=surface(albedo=mix(sand, stone, face), roughness=mix(0.95, 0.84 - 0.4 * walk, face), height=mix(0.2 + 0.1 * fuzz * grow, 0.7 * t.height + 0.12 * q + 0.1 * lump + 0.3 * w.height, face) + 0.05 * d.height))
