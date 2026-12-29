# Rhinoceros hide, 80 cm across: armour of thick grey plates with deep folds between, knobbed all over like rivets
mud = 0.4          # dried mud in the folds
@pixel(units=3, out="plate fold")
def armour(x, y):
    a, b = x + 0.18 * noise(x, y, 1.0, 1.0, 681), y + 0.18 * noise(x, y, 1.0, 1.0, 682)
    d, who = cells(a, b, 1.0, 683)
    return smoothstep(d, 0.0, 0.16), smoothstep(d, 0.06, 0.0)
p    = armour()
k    = worley(scale=46, jitter=0.7, bend=0.25, seed=684)
r    = tile_random(k.id, seed=685).value
knob = (1 - 1.7 * k.f1).clamp().pow(0.5) * (0.5 + 0.5 * r) * p.plate
wrin = fractures(mode="network", scale=13, width=0.005, width_var=0.6, wiggle=0.5, branches=0.6, rough=0.3, seed=686).depth
d    = fine_detail(size=0.02, specks=0.3, pits=0.4, seed=687)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=688)
grey = mix("#5f5a55", "#8f887f", 0.45 * knob + 0.4 * soft + 0.2 * r) * (0.55 + 0.9 * d.tone)
col  = mix(grey, "#a78d6b", (p.fold + 0.4 * wrin + (0.3 - knob).clamp()) .clamp() * soft.smoothstep(0.35, 0.6) * mud)
material(relief=0.06, tile_size=0.8, base=surface(albedo=col, roughness=0.86, height=0.7 * p.plate + 0.22 * knob - 0.12 * wrin + 0.12 * soft + 0.02 * d.height))
