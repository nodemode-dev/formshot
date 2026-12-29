# Bubble wrap, 25 cm across: rows of air cushions in milky film, some popped and wrinkled
popped = 0.15      # share of popped bubbles
@pixel(units=14, out="height id r")
def bubbles(x, y):
    h = 14 / 16
    best, me = 9, 0
    for k in range(3):
        j = floor(y / h) + k - 1
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        for q in range(3):
            c = i + q - 1
            r = hypot(x - (c + off + 0.5), y - (j + 0.5) * h)
            if r < best:
                best, me = r, 1 + (c + 14) % 14 + 14 * ((j + 16) % 16)
    return sqrt(max(1 - (best / 0.43) ** 2, 0)), me, best
b    = bubbles()
s    = tile_random(b.id, seed=2).value
pop  = (popped - s).smoothstep(0, 0.001)
wrin = fbm(freq=60, octaves=4, gain=0.65, mode="ridged", seed=3)
film = fbm(freq=9, octaves=5, gain=0.6, mode="ridged", seed=4)
rim  = (0.05 - abs(b.r - 0.44)).smoothstep(0, 0.05)
h    = mix(b.height.pow(0.7), 0.25 * b.height * wrin * 1.5, pop)
col  = mix("#aebac0", "#e3eaec", 0.45 * h + 0.35 * film + 0.3 * rim)
material(relief=0.03, tile_size=0.25, base=surface(albedo=col, roughness=0.12 + 0.1 * film + 0.12 * pop, height=0.85 * h + 0.05 * film + 0.05 * rim))
