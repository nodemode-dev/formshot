# Twisted lianas, 80 cm across: jungle climbers wound round each other like cables, flaky brown bark and a few tender green shoots

green = 0.25       # share of green vines
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id c turn")
def cable(x, y):
    best, me, cc, tt = 0, 0, 0, 0
    for g in range(3):
        px = x + 0.5 * noise(x, y, 4, 4, 711 + g) + 0.33 * g
        q = px / 1.5
        i = floor(q)
        a = (i + 8) % 4
        c0 = (q - i - 0.5) * 1.5
        phase = 6.2832 * (y / (3 if g != 1 else 2) * (1 if g != 1 else -1) + rnd(a, g, 712)) + 1.4 * noise(x, y, 3, 2, 713 + g)
        for k in range(3):
            t = phase + 2.0944 * k
            thick = 0.17 + 0.13 * rnd(a, k + 3 * g, 714)
            c = c0 - 0.3 * cos(t)
            if abs(c) < thick:
                r = sqrt(1 - (c / thick) ** 2)
                z = 0.24 + 0.14 * g + 0.17 * sin(t) + 0.95 * thick * r
                if z > best:
                    best, me, cc, tt = z, 1 + a + 4 * k + 12 * g, c / thick, t
    return best, me, cc, tt
v    = cable()
r    = tile_random(v.id, seed=715).value
fib  = fbm(freq=26, octaves=6, gain=0.72, seed=716)
fl   = peel_off(id=v.id, amount=0.35, size=0.02, stretch=3, direction="y", curl=0.7, seed=717)
d    = fine_detail(id=v.id, size=0.03, specks=0.3, pits=0.3, cracks=0.5, seed=718)
line = (0.5 + 0.5 * sin(v.c * 14 + 3 * fib))
bark = mix(ramp(r, [(0, "#6b5844"), (0.5, "#8d765c"), (1, "#a8957c")]), "#7a4e35", fl.gone * 0.7) * (0.45 + 0.7 * d.tone + 0.2 * line)
bark = mix(bark, mix("#567034", "#86a04e", d.tint) * (0.7 + 0.5 * d.tone), (green - tile_random(v.id, seed=719).value).smoothstep(0, 0.02))
on   = v.h.smoothstep(0.04, 0.12)
material(relief=0.13 * (0.5 + depth), tile_size=0.8, base=surface(albedo=mix("#1f2016", bark, on), roughness=0.82, height=v.h + 0.02 * fl.height + 0.018 * line * on + 0.012 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
