# Candy canes side by side, 12 cm across: glossy white sugar rods with red and thin green spirals, tiny bubbles
@pixel(units=6, out="height id a tw")
def canes(x, y):
    i = floor(x)
    a = (x - i - 0.5) / 0.48
    z = sqrt(max(1 - a * a, 0))
    s = atan2(a, max(z, 0.001))
    t = y / 1.2 + 0.32 * s + rnd(i, 1, 2)
    return z, 1 + i, a, t - floor(t)
c    = canes()
gloss = 0.8        # sugar shine
red  = (0.21 - abs(c.tw - 0.3)).smoothstep(0, 0.012)
green = (0.03 - abs(c.tw - 0.72)).smoothstep(0, 0.01)
thin = max((0.02 - abs(c.tw - 0.6)).smoothstep(0, 0.01), (0.02 - abs(c.tw - 0.84)).smoothstep(0, 0.01))
bub  = scatter(count=240, size=0.0035, scale=(0.3, 1), softness=1, seed=1)
soft = fbm(freq=9, octaves=4, gain=0.5, seed=2)
col  = mix(mix(mix("#e9e5dc", "#f6f3ec", soft), mix("#b8161f", "#d9353a", soft), max(red, thin * 0.8)), "#2f8a4a", green)
gap  = c.height.smoothstep(0.3, 0.05)
material(relief=0.075, tile_size=0.12, base=surface(albedo=mix(col, "#4a2a2a", gap * 0.8), roughness=0.3 - 0.24 * gloss + 0.3 * bub + 0.2 * gap, height=0.92 * c.height + 0.02 * soft - 0.02 * bub))
