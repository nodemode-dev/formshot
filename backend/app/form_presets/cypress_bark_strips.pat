# Cypress bark, 50 cm across: narrow grey-brown ribbons peeling lengthways and winding round the stem, stringy red fibre underneath

peel = 0.5         # how loose the ribbons are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=14, out="h id c")
def ribbons(x, y):
    best, me, cc = 0.05, 0, 0
    for lay in range(3):
        px = x + y * (3 / 14) * (1 if lay < 2 else -1) + 0.5 * fbm(x, y, 5, 7, 571 + 11 * lay, 3) + 0.31 * lay
        for m in range(3):
            i = floor(px) + m - 1
            w0 = floor((i * 1.0) / 14)
            for n in range(1):
                a = (i + 140) % 14
                c = px - i - 0.5
                g = 0.55 + 0.45 * noise(x, y, 1.1, 5, 572 + 13 * lay)
                w = 0.44 * smoothstep(g, 0.28, 0.6)
                q = abs(c) / max(w, 0.02)
                if q < 1:
                    z = 0.25 + 0.2 * lay + 0.16 * noise(x, y, 1.4, 4, 573 + 7 * lay) + 0.18 * q ** 3 * peel
                    if z > best:
                        best, me, cc = z, 1 + lay * 3 + floor(3 * g), c / 0.44
    return best, me, cc
s    = ribbons()
fib  = aniso_noise(scale=(200, 8), octaves=5, gain=0.75, seed=574)
r    = fbm(freq=9, octaves=5, gain=0.6, seed=575)
d    = fine_detail(size=0.02, specks=0.25, pits=0.15, cracks=0.4, seed=576)
q    = tile_random(s.id, seed=577).value
top  = ramp(0.4 * q + 0.3 * r + 0.3 * fib, [(0.1, "#6d5b4d"), (0.5, "#94806d"), (0.9, "#b5a594")]) * (0.5 + 0.75 * d.tone)
low  = mix("#5e3222", "#93573a", fib)
material(relief=0.022 * (0.5 + depth), tile_size=0.5, base=surface(albedo=mix(low, top, s.h.smoothstep(0.12, 0.35)), roughness=0.88, height=s.h + 0.16 * fib + 0.03 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
