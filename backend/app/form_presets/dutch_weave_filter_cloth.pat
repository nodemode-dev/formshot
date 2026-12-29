# Dutch-weave filter cloth, 4 mm across: stainless wire cloth, thin wires packed tight over a few thick ones, no light through, little ridges in rows
stain = 0.35       # filter cake left in the weave
@pixel(units=8, out="height id")
def form(x, y):
    j = floor(y * 3)
    f = (y * 3 - j - 0.5) * 2
    s = 1 - 2 * (j % 2)
    c = cos(3.1416 * x) * s
    z = 0.4 + 0.32 * c + 0.3 * sqrt(max(1 - f * f, 0))
    me = 1 + j
    a = (x - floor(x) - 0.5) * 2
    w = 0.42 + 0.22 * sqrt(max(1 - (a / 0.6) ** 2, 0))
    if abs(a) < 0.6 and w > z:
        z, me = w, 60 + floor(x)
    return z, me
m    = form()
r    = tile_random(m.id, seed=778).value
fine = fbm(freq=100, octaves=3, gain=0.9, seed=785)
draw = aniso_noise(scale=(8, 200), octaves=3, gain=0.75, seed=792)
cake = (fbm(freq=6, octaves=8, gain=0.69, seed=799) - m.height * 0.5 - 0.42 + 0.4 * stain).smoothstep(0, 0.1)
mud  = cake.threshold(0.6)
material(relief=0.1, tile_size=0.004, base=surface(albedo=mix(mix("#a0a4a7", "#d9dbdc", 0.4 * r + 0.3 * draw + 0.3 * fine), "#7d684d", mud), metallic=1 - mud, roughness=mix(0.22 + 0.12 * draw, 0.85, mud), height=m.height + 0.05 * mud))
