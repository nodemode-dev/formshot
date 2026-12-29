# Wet cobbles, 1.8 m across: dark rounded stones with rain standing between, mirror puddles over the low ones
rain = 0.5         # water level
w    = worley(scale=11, jitter=0.7, bend=0.25, seed=1)
r, q = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value
dome = w.border.smoothstep(0.02, 0.4).pow(0.6)
face = w.border.smoothstep(0.03, 0.08)
slow = fbm(freq=2, octaves=4, gain=0.5, seed=4)
d    = fine_detail(size=0.02, specks=0.45, pits=0.35, seed=5)
h    = 0.55 * dome + 0.12 * q * face + 0.4 * slow + 0.03 * d.height
lev  = 0.3 + 0.3 * rain
wet  = (lev - h).smoothstep(-0.01, 0.02)
stone = ramp(r, [(0, "#3f4145"), (0.4, "#54555a"), (0.7, "#655f5a"), (1, "#47484d")]) * (0.5 + 0.9 * d.tone)
mud  = mix("#2f2922", "#4a4136", d.tint)
material(relief=0.045, tile_size=1.8, base=surface(albedo=mix(mix(mud, stone, face), "#2a2926", wet * 0.6), roughness=mix(0.22 + 0.2 * d.tone, 0.03, wet), height=max(h, lev)))
