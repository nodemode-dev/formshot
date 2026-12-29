# Crack willow bark, 50 cm across: thick grey-brown ridges crossing at steep angles, deep crooked clefts, yellow-green algae in the wet

algae = 0.4        # yellow-green algae
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
cleft = 0.5        # width of the clefts
@pixel(units=6, out="h top")
def crossing(x, y):
    px = x + 0.7 * fbm(x, y, 1.9, 2.4, 441, 5)
    py = y + 0.8 * fbm(x, y, 2, 2, 442, 3)
    a = abs(sin(3.14159 * (px + py * 0.3333)))
    b = abs(sin(3.14159 * (px * 0.8333 - py * 0.5 + 0.2)))
    lo = 0.28 + 0.4 * cleft
    ra, rb = smoothstep(a, lo - 0.25, lo + 0.25), smoothstep(b, lo - 0.25, lo + 0.25)
    wa = 0.5 + 0.5 * noise(x, y, 1.1, 1.4, 443)
    return max(ra * (0.6 + 0.4 * wa), rb * (1 - 0.4 * wa)), max(ra * wa, rb * (1 - wa))
c    = crossing()
b    = broken_plates(size=0.09, smallest=0.01, stretch=2, angle=0, stray=0.5, amount=0.7, seed=444)
fib  = aniso_noise(scale=(70, 9), octaves=5, gain=0.72, seed=445)
d    = fine_detail(size=0.03, specks=0.35, pits=0.4, cracks=0.5, seed=446)
h    = c.h * (0.8 + 0.25 * fib) + 0.12 * b.height
bark = palette(colors=[(0, "#6f675a"), (0.4, "#8b8170"), (0.75, "#5d5347"), (1, "#9b9382")], size=0.07, speckle=0.4, seed=447) * (0.3 + 0.4 * c.h + 0.75 * d.tone)
bark = mix(bark, mix("#7c8443", "#a5a963", d.tint), fbm(freq=5, octaves=7, gain=0.68, seed=448).smoothstep(0.66 - 0.3 * algae, 0.76) * 0.75 * c.top.smoothstep(0.1, 0.6))
material(relief=0.06 * (0.5 + depth), tile_size=0.5, base=surface(albedo=mix("#2b241d", bark, c.h.smoothstep(0.04, 0.35)), roughness=0.92, height=h + 0.08 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
