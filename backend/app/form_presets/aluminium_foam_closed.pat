# Aluminium foam, sawn, 6 cm across: closed bubbles of every size cut open, thin bright walls between shadowed hollows
wall = 0.06        # thickness of the walls (0.03 to 0.12)
@pixel(units=6, out="depth id rim")
def form(x, y):
    d, who = cells(x + 0.06 * noise(x, y, 0.5, 0.5, 680), y + 0.06 * noise(x, y, 0.5, 0.5, 687), 0.85, 694)
    w = wall * (0.7 + 0.8 * rnd(floor(who * 999), 1, 701))
    e = d - w
    z = 1
    if e > 0:
        z = 1 - (0.35 + 0.65 * who) * sqrt(clamp(e / 0.32, 0, 1)) 
    d2, w2 = cells(x, y, 0.27, 708)
    if w2 < 0.4 and d2 > 0.04:
        z = min(z, max(z - 0.25 * sqrt(clamp((d2 - 0.04) / 0.1, 0, 1)), 0))
    return z, 1 + floor(who * 999), smoothstep(e, 0.03, 0)
m    = form()
r    = tile_random(m.id, seed=715).value
saw  = aniso_noise(scale=(5, 260), octaves=3, gain=0.8, seed=722)
top  = m.depth.smoothstep(0.93, 1)
soft = fbm(freq=30, octaves=5, gain=0.65, seed=729)
material(relief=0.11, tile_size=0.06, base=surface(albedo=mix(mix("#8c9095", "#b9bdc1", 0.5 * soft + 0.5 * r), mix("#d0d2d4", "#edeeee", saw), top), metallic=1, roughness=mix(0.42 + 0.14 * soft, 0.24 + 0.16 * saw, top), height=m.depth + 0.02 * soft))
