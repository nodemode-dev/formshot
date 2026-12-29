# Gabion, 1.2 m across: broken limestone packed behind welded wire, rust at the crossings
p    = rocks(size=0.15, smallest=0.012, large=0.5, amount=1, chunky=0.7, rough=0.45, rounding=0.1, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.03, specks=0.4, pits=0.25, seed=4)
rusty = 0.35       # rust on the wire
@pixel(units=10, out="wire cross")
def net(x, y):
    a, b = abs(x - floor(x) - 0.5), abs(y - floor(y) - 0.5)
    w = 0.045
    z = 0
    if a < w:
        z = sqrt(1 - (a / w) ** 2)
    if b < w:
        z = max(z, 0.9 * sqrt(1 - (b / w) ** 2))
    return z, smoothstep(hypot(a, b), 0.2, 0.05)
n    = net()
stone = ramp(r, [(0, "#8d8a82"), (0.4, "#aaa69c"), (0.7, "#c0b8a8"), (0.9, "#8f7a62")]) * (0.55 + 0.6 * d.tone + 0.25 * f)
red  = (n.cross + fbm(freq=20, octaves=5, gain=0.7, seed=5) - 1.25 + 0.8 * rusty).smoothstep(0, 0.2)
on   = n.wire.threshold(0.1)
wire = mix("#a3a7a9", "#7a4527", red)
material(relief=0.06, tile_size=1.2, base=surface(albedo=mix(mix(stone, "#4a443b", p.ground), wire, on), metallic=on * (1 - red.threshold(0.5)), roughness=mix(0.88, 0.45 + 0.35 * red, on), height=mix(0.86 * p.height, 0.88 + 0.12 * n.wire, on)))
