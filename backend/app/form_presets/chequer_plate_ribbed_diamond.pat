# Ribbed chequer plate, 30 cm across: old cast floor plate, thin raised ribs crossing in long diamonds, rust and dust in every field
rust = 0.45        # rust in the fields
@pixel(units=4, out="height id cross_")
def form(x, y):
    a, b = x + y * 0.5, x - y * 0.5
    a, b = a * 1.5, b * 1.5
    i, j = floor(a), floor(b)
    e, f = abs(a - round(a)), abs(b - round(b))
    d = min(e, f)
    return smoothstep(d, 0.12, 0.06), 1 + (i % 6) + 12 * (j % 6), smoothstep(max(e, f), 0.14, 0.05)
m    = form()
r    = tile_random(m.id, seed=141).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.5, seed=148)
soft = fbm(freq=5, octaves=9, gain=0.69, seed=155)
on   = ((1 - m.height) * 0.35 + soft + 0.15 * r + 0.15 * d.tone - 0.95 + 0.5 * rust).smoothstep(0, 0.12)
ox   = palette(colors=["#5e3521", "#804a2e", "#9d6540", "#4a2f22"], size=0.05, seed=162) * (0.55 + 0.9 * d.tone)
iron = mix(mix("#7f8182", "#9d9f9f", d.tone), "#d2d4d4", m.height * (soft - 0.3).clamp() * 1.6)
red  = on.threshold(0.5)
material(relief=0.02, tile_size=0.3, base=surface(albedo=mix(iron, ox, red), metallic=1 - red, roughness=mix(0.36 + 0.14 * d.tone - 0.08 * m.height, 0.9, red), height=m.height + 0.12 * m.cross_ + 0.06 * d.height + 0.04 * red))
