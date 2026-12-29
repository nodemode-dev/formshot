# Laser-sintered titanium, 2 cm across: a powder-bed print, hatch squares turned against each other, melt tracks like tiny welds, stuck grains
powder = 0.4       # grains stuck to the surface
@pixel(units=6, out="track id chev edge")
def form(x, y):
    x, y = (x + 0.45) % 6, (y + 0.45) % 6
    i, j = floor(x), floor(y)
    a, b = x - i, y - j
    if (i + j) % 2 > 0.5:
        a, b = b, 1 - a
    c = i % 6 + 6 * (j % 6)
    q = b * 9 + 0.12 * noise(x, y, 0.4, 0.4, 467)
    k = floor(q)
    v = 2 * (q - k) - 1
    s = 1 - 2 * (k % 2)
    p = (a * s + 0.05 * v * v) * 16 + rnd(k, c, 474)
    f = p - floor(p)
    e = min(min(a, 1 - a), min(b, 1 - b))
    return sqrt(max(1 - v * v * 0.95, 0)), 1 + c, f, smoothstep(e, 0.03, 0.0)
m    = form()
r    = tile_random(m.id, seed=481).value
g    = scatter(count=int(100 + 900 * powder), size=0.008, scale=(0.4, 1), profile="dome", softness=1, seed=488)
soft = fbm(freq=6, octaves=7, gain=0.66, seed=495)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=502)
material(relief=0.025, tile_size=0.02, base=surface(albedo=mix(mix("#8e8d8c", "#cfcdc9", 0.3 * r + 0.35 * m.chev + 0.35 * m.track), "#b0a38e", soft.smoothstep(0.5, 0.75) * 0.5), metallic=1, roughness=0.3 + 0.12 * m.chev + 0.12 * fine + 0.1 * r, height=0.35 * m.track + 0.08 * m.chev + 0.2 * m.edge + 0.08 * r + 0.55 * g.height + 0.12 * soft))
