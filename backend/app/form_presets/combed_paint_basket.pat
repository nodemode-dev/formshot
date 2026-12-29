# Combed paint, 60 cm across: wet glaze combed with a rubber comb, checks of straight and wavy lines crossing, sharp little ridges
ridge = 0.5        # height of the ridges
@pixel(units=6, out="line id edge")
def form(x, y):
    i, j = floor(x + 0.5) % 6, floor(y + 0.5) % 6
    a, b = x - round(x), y - round(y)
    s = (i + j) % 2
    c = i + 6 * j
    if s > 0.5:
        a, b = b, a
        w = 0.05 * sin(a * 12.5664 + 0.4 * rnd(c, 1, 795))
    else:
        w = 0.012 * sin(a * 6 + 6 * rnd(c, 1, 802))
    t = (b + w + 0.05 * (rnd(c, 2, 809) - 0.5) * a * 2 + 0.006 * noise(x, y, 0.3, 0.3, 816)) * 11
    k = floor(t)
    f = abs(t - k - 0.5) * 2
    e = 0.5 - max(abs(a), abs(b))
    return smoothstep(f, 0.75, 0.45) , 1 + c, e
m    = form()
r    = tile_random(m.id, seed=823).value
drag = fbm(freq=60, octaves=4, gain=0.8, seed=830)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=837)
v    = (m.line * (0.8 + 0.3 * r) + 0.5 * (drag - 0.5) * (1 - m.line)).clamp()
lip  = (m.line * (1 - m.line) * 4).clamp()
material(relief=0.006, tile_size=0.6, base=surface(albedo=mix(mix("#e0b56a", "#eecb88", soft), mix("#6d2f26", "#8f4634", 0.5 * drag + 0.5 * soft), v), metallic=0, roughness=0.3 + 0.12 * drag + 0.06 * soft, height=ridge * (0.5 * v + 0.35 * lip) + 0.03 * drag))
