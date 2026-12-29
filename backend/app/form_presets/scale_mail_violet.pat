# Dragon-skin mail, 60 cm across: pointed scales with a violet to teal sheen
sheen = 0.6        # colour shift
@pixel(units=9, out="h id lift")
def scales(x, y):
    for k in range(3):
        j = floor(y * 1.3333) + k
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - (i + off + 0.5), y * 1.3333 - j
        w = 0.56 * (1 - max(dy + 1.0, 0) / 2.0)
        if dy > -2 and dy < 0.999 and abs(dx) < 0.5 * sqrt(max(1 - dy, 0)):
            return (1 - dy) * 0.4 + 0.25 * (1 - abs(dx) * 2), 1 + (i + 9) % 9 + 9 * ((j + 12) % 12), 1 - abs(dx) * 2
    return 0, 0, 0
s    = scales()
r    = tile_random(s.id, seed=1).value
fine = aniso_noise(scale=(160, 30), octaves=4, gain=0.8, seed=2)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=3)
col  = ramp((0.5 * soft + 0.3 * r + 0.3 * s.lift * sheen).clamp(), [(0.1, "#2e1c4a"), (0.45, "#5b3a8c"), (0.7, "#3f7a9c"), (0.95, "#7fd0c4")])
material(relief=0.03, tile_size=0.6, base=surface(albedo=col * (0.6 + 0.5 * s.lift), roughness=0.22 + 0.16 * fine, height=s.h + 0.03 * fine))
