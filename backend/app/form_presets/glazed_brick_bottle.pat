# Bottle-green glazed brick, 1.2 m across: pub-front bricks with rounded arrises, streaky glaze, thin pale joints
streak = 0.5       # streaks in the glaze
t    = tiles(count=(5, 16), row_offset=0.5, gap=0.004, bevel=0.007, height_var=0.12, wear=0.15, seed=1)
r    = tile_random(t.id, seed=2).value
flow = warp(aniso_noise(scale=(60, 8), octaves=5, gain=0.65, seed=3), amount=0.01, freq=12, seed=4)
face = t.height.smoothstep(0.03, 0.2)
pin  = scatter(count=700, size=0.0022, scale=(0.4, 1), softness=1, seed=5)
col  = ramp(0.4 * r + streak * 0.5 * flow + 0.35 * (1 - t.edge), [(0.1, "#0c2a1d"), (0.4, "#14493a"), (0.7, "#2a6f55"), (1, "#5a9c7c")])
joint = mix("#a39a8a", "#c6beae", fbm(freq=110, octaves=4, gain=0.85, seed=6))
material(relief=0.008, tile_size=1.2, base=surface(albedo=mix(joint, mix(col, "#0a1a12", pin * 0.6), face), roughness=mix(0.9, 0.08 + 0.1 * flow, face), height=0.85 * t.height + 0.05 * flow * face - 0.05 * pin))
