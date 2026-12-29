# Mallard wing mirror, 12 cm across: overlapping flight feathers with a panel of violet blue framed in black and white
shine = 0.7        # gloss of the blue
@pixel(units=8, out="height id a barb v")
def vanes(x, y):
    sx = x + 0.35 * sin(6.2832 * y / 8)
    i = floor(sx)
    a = sx - i
    u = i % 8
    v = y / 8 + 0.03 * a * a + 0.018 * (rnd(u, 1, 961) - 0.5)
    b = 0.5 + 0.5 * sin(150.8 * (v + 0.09 * a) + 2 * noise(x, y, 0.5, 0.5, 962))
    split = smoothstep(noise(a + 3 * u, y - 1.2 * a, 0.9, 0.16, 963), 0.7, 0.85) * a
    return 0.25 + 0.55 * a - 0.25 * smoothstep(a, 0.93, 1.0) - 0.12 * split, 1 + u, a, b, v - floor(v)
f    = vanes()
r    = tile_random(f.id, seed=971).value
blue = ramp(0.5 * f.a + 0.25 * r + 0.3 * f.barb, [(0.1, "#2b2f7e"), (0.45, "#3553c4"), (0.75, "#5a7be0"), (1, "#8a6fd0")])
drab = mix("#6b5f55", "#9c8f82", 0.4 * f.a + 0.4 * f.barb + 0.2 * r)
@pixel(units=1, out="blue black white")
def mirror_(x, y, v=f.v):
    d = abs(v - 0.5)
    return smoothstep(d, 0.2, 0.19), smoothstep(d, 0.262, 0.252), smoothstep(d, 0.325, 0.315)
m    = mirror_()
col  = mix(mix(mix(drab, "#efece4", m.white), "#26252b", m.black), blue, m.blue)
col  = col * (0.72 + 0.3 * f.barb) * (0.8 + 0.2 * f.a)
rach = (0.05 - abs(f.a - 0.72)).smoothstep(0, 0.03)
material(relief=0.045, tile_size=0.12, base=surface(albedo=mix(col, "#3a332f", rach * 0.5), roughness=0.62 - 0.38 * shine * m.blue * f.barb, height=f.height + 0.03 * f.barb + 0.06 * rach))
