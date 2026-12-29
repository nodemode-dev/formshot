# Vesicular basalt, 50 cm across: dark lava stone sawn open, gas bubbles of every size, ash caught in some of them
bubbles = 0.5      # share of the surface that is bubble
where = fbm(freq=3, octaves=5, gain=0.6, seed=1).smoothstep(0.2, 0.75)
big   = scatter(density=where, count=int(260 + 500 * bubbles), size=0.018, scale=(0.35, 1), evenness=0.4, softness=1, value=(0.6, 1), rough=0.35, seed=2)
small = scatter(count=int(1500 + 3000 * bubbles), size=0.005, scale=(0.3, 1), evenness=0.2, softness=1, value=(0.5, 1), rough=0.3, seed=3)
hole  = max(big, 0.45 * small)
d     = fine_detail(size=0.015, specks=0.5, pits=0.3, seed=4)
rock  = palette(colors=[(0, "#3c3a39"), (0.5, "#4a4847"), (0.8, "#57524d"), (1, "#333234")], size=0.1, seed=5) * (0.5 + d.tone)
ash   = (tile_random(big.id, seed=6).value - 0.72).smoothstep(0, 0.02) * big.smoothstep(0.3, 0.7)
material(relief=0.014, tile_size=0.5, base=surface(albedo=mix(rock * (1 - 0.45 * hole), "#a3907a", ash * 0.7), roughness=0.82 + 0.12 * d.tone, height=0.9 + 0.08 * d.height - 0.85 * hole))
