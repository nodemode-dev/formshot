# Riveted aircraft skin, 1.5 m across: lapped aluminium panels, flush rivets in double rows, polish gone cloudy
haze = 0.4         # dull oxide
t    = tiles(count=(2, 3), row_offset=0.5, gap=0.0016, bevel=0.002, height_var=0.25, seed=1)
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
edge = min(min(t.uv.x, 1 - t.uv.x) * 0.5, min(t.uv.y, 1 - t.uv.y) * 0.333)
grid = tiles(count=(60, 60), gap=0, bevel=0)
cx, cy = grid.uv.x - 0.5, grid.uv.y - 0.5
dot  = 0.3 - (cx * cx + cy * cy).pow(0.5)
rows_ = (edge - 0.008).smoothstep(0, 0.001) * (0.025 - edge).smoothstep(0, 0.001)
head = dot.smoothstep(0, 0.12) * rows_
ringd = (0.05 - abs(dot)).smoothstep(0, 0.05) * rows_
oil  = fbm(freq=4, octaves=4, gain=0.5, seed=4)
cloud = fbm(freq=5, octaves=8, gain=0.68, seed=5)
hair = scratches(count=500, length=(0.03, 0.2), width=0.0006, angle_spread=40, seed=6)
streak = trickle(head, direction="right", length=0.05, spacing=0.004, chance=0.4, width=0.002, seed=7)
col  = mix("#b4b7ba", "#d5d7d8", 0.5 * r + 0.3 * cloud + 0.2 * hair)
material(relief=0.004, tile_size=1.5, base=surface(albedo=mix(col, "#8c8a86", max(ringd * 0.5, streak.out * 0.35)), metallic=1, roughness=0.18 + 0.1 * s + haze * 0.35 * cloud.smoothstep(0.4, 0.7) + 0.12 * hair,
    height=0.6 * t.height + 0.2 * oil + 0.22 * head - 0.2 * ringd))
