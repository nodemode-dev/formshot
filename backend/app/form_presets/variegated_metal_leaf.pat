# Variegated metal leaf, 60 cm across: heat-coloured brass leaf laid in squares, red, green and blue flames in each sheet, black size at the cracks
gaps = 0.4         # tears between the leaves
t    = tiles(count=(4, 4), gap=0, bevel=0, row_jitter=0.2, seed=263)
r, s = tile_random(t.id, seed=270).value, tile_random(t.id, seed=277).value
flow = vec2(fbm(freq=4, octaves=3, gain=0.5, seed=284) - 0.5, fbm(freq=4, octaves=3, gain=0.5, seed=291) - 0.5)
rad  = ((t.uv.x - 0.5) * (t.uv.x - 0.5) + (t.uv.y - 0.5) * (t.uv.y - 0.5)).pow(0.5)
w    = warp(fbm(freq=7, octaves=5, gain=0.6, seed=298), by=flow, amount=0.2)
v    = (1.2 * rad + 0.9 * (w - 0.5) + 0.25 * r + 0.1).clamp()
wrin = fbm(freq=34, octaves=5, gain=0.7, mode="ridged", seed=305)
rim  = min(min(t.uv.x, 1 - t.uv.x), min(t.uv.y, 1 - t.uv.y))
tear = fbm(freq=20, octaves=6, gain=0.72, seed=312)
crack = fractures(mode="network", scale=10, width=0.002, wiggle=0.5, branches=0.7, detail=30, seed=319).depth
off  = max((0.05 * gaps * tear * 2 - rim).smoothstep(0, 0.004), (crack * (tear + 0.3 * gaps)).smoothstep(0.42, 0.55)).threshold(0.5)
leaf = ramp(v, [(0, "#e8c566"), (0.3, "#dfb052"), (0.45, "#d0774a"), (0.58, "#b8506a"), (0.7, "#6f7fb4"), (0.83, "#63a89a"), (1, "#c7b765")])
material(relief=0.002, tile_size=0.6, base=surface(albedo=mix(leaf * (0.88 + 0.2 * wrin), mix("#26221f", "#3f342c", tear), off), metallic=1 - off, roughness=mix(0.2 + 0.16 * wrin + 0.06 * s, 0.6, off), height=0.5 + 0.2 * wrin + 0.12 * (1 - off)))
