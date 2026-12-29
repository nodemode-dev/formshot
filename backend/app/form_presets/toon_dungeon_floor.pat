# Cartoon dungeon floor, 2.4 m across: chunky violet-grey slabs with chipped corners
chips = 0.4        # chipped corners
t    = tiles(count=(4, 4), row_offset=0.5, gap=0.012, bevel=0.022, height_var=0.25, corner=0.014, size_var=0.1, seed=1)
r    = tile_random(t.id, seed=2).value
n1   = fbm(freq=7, octaves=3, gain=0.42, seed=3)
face = t.height.smoothstep(0.1, 0.4)
rim  = face * (1 - t.height.smoothstep(0.55, 0.95))
nick = (n1 - 0.75 + 0.3 * chips).smoothstep(0, 0.03) * rim
bolt = 0 * r
col  = mix("#5c5670", "#726b88", (0.6 * r + 0.8 * (n1 - 0.4)).smoothstep(0.3, 0.42))
col  = mix(mix(col, "#8c86a3", max(rim * 0.8, bolt.smoothstep(0.1, 0.3))), "#5c5670" * 0.45, 1 - face)
material(relief=0.045, tile_size=2.4, base=surface(albedo=col, roughness=0.8, height=0.75 * t.height + 0.05 * r - 0.2 * nick + 0.2 * bolt))
