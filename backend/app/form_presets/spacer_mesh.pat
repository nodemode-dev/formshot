# Spacer mesh, 5 cm across: thick air mesh, a bright face of six-sided holes and dark cross threads deep below, orange over graphite, trainers and backpacks
deep = 0.7         # depth of the holes
hx   = hex(count=(8, 9), gap=0.01, bevel=0.03, seed=556)
hole = hx.height.smoothstep(0.25, 0.8)
@pixel(units=64, out="t a")
def yarns(x, y):
    f = (x + 0.35 * sin(6.2832 * y / 2)) - floor(x + 0.35 * sin(6.2832 * y / 2)) - 0.5
    g = y - floor(y) - 0.5
    return sqrt(max(1 - (f / 0.52) ** 2, 0)) * (0.65 + 0.35 * cos(3.1416 * g)), (floor(x) + floor(y)) % 2
y1   = yarns()
@pixel(units=40, out="height tone")
def below_(x, y):
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    return max(sqrt(max(1 - (a / 0.27) ** 2, 0)), 0.8 * sqrt(max(1 - (b / 0.27) ** 2, 0))), 0.5 + 0.3 * noise(x, y, 0.6, 0.6, 861)
low  = below_()
fine = fbm(freq=128, octaves=4, gain=1.0, seed=736)
face = mix("#a8451c", "#ef8446", 0.55 * y1.t + 0.2 * y1.a + 0.25 * fine)
back = mix("#1f2124", "#6b7078", low.height * (0.5 + 0.5 * low.tone))
rim  = hole.smoothstep(0, 0.5) * (1 - hole.smoothstep(0.5, 1))
body = mix(face * (1 - 0.25 * rim), back, hole.smoothstep(0.45, 0.6))
material(relief=0.07, tile_size=0.05, base=surface(albedo=body, roughness=0.55 + 0.2 * fine, height=mix(0.85 + 0.1 * y1.t, 0.85 - 0.8 * deep + 0.12 * low.height, hole)))
