# Washed aggregate paving, 50 cm across: river pebbles in brown, white and slate standing out of grey mortar
wash = 0.55        # how deep the mortar was washed out
a    = scatter(count=1100, size=0.02, scale=(0.45, 1), evenness=0.75, softness=1, rough=0.35, value=(0.7, 1), shape="pebble", seed=1)
b    = scatter(count=2600, size=0.008, scale=(0.5, 1), evenness=0.5, softness=1, rough=0.35, value=(0.5, 0.7), seed=2)
top  = (a.height - b.height * 0.6).threshold(0.0)
who  = mix_id(b.id, a.id, top)
h    = max(a.height, 0.6 * b.height)
r    = tile_random(who, seed=3).value
d    = fine_detail(id=who, size=0.012, specks=0.4, pits=0.15, seed=4)
stone = ramp(r, [(0, "#8d6e55"), (0.22, "#d0c6b4"), (0.4, "#5c6063"), (0.58, "#b08d68"), (0.76, "#7a7a76"), (0.9, "#e4dfd3")], interpolation="constant") * (0.55 + 0.9 * d.tone)
mort = mix("#77736c", "#a29d94", fbm(freq=100, octaves=5, gain=0.9, seed=5))
on   = h.smoothstep(0.12, 0.28)
material(relief=0.014, tile_size=0.5, base=surface(albedo=mix(mort, stone, on), roughness=mix(0.93, 0.48 + 0.16 * d.tone, on), height=max(0.35 - 0.3 * wash + 0.08 * fbm(freq=80, octaves=4, gain=0.85, seed=6), h * 0.95) + 0.02 * d.height))
