# Sunk square knurl, 3 cm across: hollow pyramids rolled into bronze in straight rows, narrow flat lands between them, worn pale
worn = 0.5         # pale wear on the lands
@pixel(units=11, out="height id land")
def form(x, y):
    x, y = (x + 0.3) % 11, (y + 0.3) % 11
    i, j = floor(x), floor(y)
    a, b = abs(x - i - 0.5), abs(y - j - 0.5)
    e = max(a, b)
    z = smoothstep(e, 0.0, 0.42) * 0.0 + min(e / 0.4, 1)
    if a > b:
        z -= 0.02
    return z, 1 + i + 11 * j, smoothstep(e, 0.38, 0.42)
m    = form()
r    = tile_random(m.id, seed=621).value
d    = fine_detail(size=0.03, specks=0.3, pits=0.25, seed=628)
soft = fbm(freq=5, octaves=8, gain=0.68, seed=635)
rub  = m.land * (soft + 0.4 * worn - 0.5).smoothstep(0, 0.25)
old  = (1 - m.height).smoothstep(0.3, 1)
material(relief=0.035, tile_size=0.03, base=surface(albedo=mix(mix(mix("#a5794c", "#c79a68", d.tone), "#7b5f42", old * 0.7), "#e6c08e", rub), metallic=1, roughness=0.34 + 0.16 * d.tone + 0.15 * old - 0.12 * rub, height=m.height + 0.02 * r + 0.02 * d.height))
