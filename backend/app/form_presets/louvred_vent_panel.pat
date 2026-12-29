# Louvred vent panel, 50 cm across: rows of pressed louvres standing out of painted sheet, dark slots below each hood, dust on top
dust = 0.4         # dust on the hoods
@pixel(units=4, out="height slot id top")
def form(x, y):
    x, y = (x + 0.5) % 4, (y + 0.1) % 4
    q = x / 2
    i = floor(q)
    a = (q - i - 0.5) * 2
    v = y * 2.5
    j = floor(v)
    t = v - j
    w = 0.82
    side = smoothstep(w - abs(a), 0, 0.14)
    z = 0
    if t < 0.62:
        z = side * (t / 0.62) ** 0.8 * smoothstep(0.64 - t, 0, 0.05)
    s = side * smoothstep(t, 0.6, 0.64) * smoothstep(t, 0.84, 0.72)
    return z, s, 1 + i + 2 * j, side * smoothstep(t, 0.05, 0.3) * smoothstep(t, 0.6, 0.45)
m    = form()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=335)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=342)
k    = peel_off(height=m.height, amount=0.05, size=0.012, rough=0.8, seed=349)
bare = k.gone.threshold(0.5)
hood = mix(mix("#5f7670", "#7a918a", 0.5 * d.tone + 0.5 * soft), "#b3ab9a", m.top * dust * soft.smoothstep(0.35, 0.6) * 0.7)
material(relief=0.05, tile_size=0.5, base=surface(albedo=mix(mix(hood, "#23282a", m.slot), mix("#8f9294", "#b8babb", d.tone), bare), metallic=bare, roughness=0.42 + 0.14 * d.tone + 0.25 * m.top * dust + 0.15 * m.slot, height=m.height - 0.25 * m.slot + 0.01 * d.height))
