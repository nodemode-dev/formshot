# Black locust bark, 70 cm across: very deep yellow-brown ridges plaited over each other like thick ropes, every strand with its own diagonal grain

deep = 0.6         # depth of the furrows
rain = 0.08        # wet after rain
@pixel(units=6, out="h id across fibre")
def plait(x, y):
    best, me, ac, fi = 0, 0, 0, 0
    px = x + 0.22 * fbm(x, y, 1.5, 2.5, 541, 4)
    py = y + 0.35 * fbm(x, y, 2, 2, 542, 2)
    for k in range(2):
        s = 2 * k - 1
        q = px + s * py * 0.3333
        i = floor(q)
        a = (i + 60) % 2 + 2 * k
        c = (q - i - 0.5) / 0.36
        if abs(c) < 1:
            wave = 0.5 + 0.5 * sin(3.14159 * (px * 1.0 - s * py * 0.3333) + 3.14159 * k + 1.2 * noise(x, y, 2, 2, 543))
            h = 0.25 + 0.75 * sqrt(1 - c * c) * (0.62 + 0.38 * wave)
            if h > best:
                best, me, ac = h, 1 + a, c
                fi = q * 9 - s * 3 * py
    return best, me, ac, fi
b    = plait()
fib  = warp(aniso_noise(scale=(80, 12), octaves=5, gain=0.72, seed=544), amount=0.04, freq=3, seed=545)
cr   = worley(scale=20, stretch=4, bend=0.8, seed=546)
split = (0.12 - cr.border).smoothstep(0, 0.1)
d    = fine_detail(size=0.03, specks=0.3, pits=0.35, cracks=0.4, seed=547)
h    = b.h * (0.85 + 0.2 * fib) - 0.14 * split * b.h
bark = palette(colors=[(0, "#847055"), (0.45, "#a18a69"), (0.8, "#6b5a45"), (1, "#97917c")], size=0.1, seed=548) * (0.25 + 0.5 * h + 0.65 * d.tone)
material(relief=0.05 + 0.07 * deep, tile_size=0.7, base=surface(albedo=mix("#2a2119", mix(bark, "#4d3e2c", split * 0.5), h.smoothstep(0.05, 0.4)), roughness=0.92, height=h + 0.05 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
