# Plate heat exchanger, 50 cm across: pressed stainless plate with steep chevron corrugations meeting in the middle, ridges pitted where plates touched
scale_ = 0.35      # lime left in the valleys
@pixel(units=4, out="height top id")
def form(x, y):
    x, y = (x + 0.6) % 4, (y + 0.1) % 4
    q = x / 2
    i = floor(q)
    a = abs(q - i - 0.5) * 2
    s = 1 - 2 * (i % 2)
    t = (y + s * a * 0.95) * 2
    k = floor(t)
    w = 0.5 + 0.5 * cos(6.2832 * (t - k))
    u = (a * 7 + 0.5 * (k % 2))
    touch = smoothstep(hypot((u - floor(u) - 0.5) / 7, (t - k - round(t - k)) / 2), 0.05, 0.02)
    return w ** 0.8, touch, 1 + k % 8 + 12 * i
m    = form()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=691)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=698)
roll = aniso_noise(scale=(200, 6), octaves=3, gain=0.75, seed=705)
lime = ((1 - m.height) * 0.5 + soft - 0.75 + 0.6 * scale_).smoothstep(0, 0.4)
material(relief=0.045, tile_size=0.5, base=surface(albedo=mix(mix("#a6aaad", "#dee0e1", 0.4 * roll + 0.3 * d.tone + 0.3 * m.height), mix("#b3a78e", "#d8cdb6", d.tone), lime * 0.8), metallic=1, roughness=0.2 + 0.12 * roll + 0.1 * m.top + 0.25 * lime, height=m.height - 0.05 * m.top + 0.02 * lime * d.tone))
