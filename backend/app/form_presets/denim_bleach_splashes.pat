# Bleach-splashed denim, 60 cm across: drops and long splashes burnt out to cream with rusty rims on black denim
splash = 0.55      # size of the splashes
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=781), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=765), w.across)
soft = fbm(freq=3, octaves=7, gain=0.64, seed=108)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=245)
r    = tile_random(w.id, seed=483).value
blue = mix("#29292d", "#4b4b51", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
a    = scatter(count=46, shape="disc", size=0.1, scale=(0.12, 1), softness=0.6, outline="natural", seed=561)
b    = scatter(count=150, shape="disc", size=0.022, scale=(0.15, 1), softness=0.6, outline="natural", seed=562)
s    = scratches(count=16, length=(0.12, 0.4), width=0.03, width_var=0.6, angle=35, angle_spread=40, curve=0.6, breakup=0.7, profile="round", seed=563)
d    = warp(max(max(a, b), s), amount=0.012, freq=20, octaves=4, seed=564)
d    = d * (0.6 + 0.8 * splash)
rim  = d.smoothstep(0.08, 0.22)
core = d.smoothstep(0.25, 0.6)
body = mix(mix(cloth, mix("#8a5a3a", "#b98355", yarn_), rim * 0.9), mix("#d3bf9d", "#eee4cd", yarn_), core)
material(relief=0.004, tile_size=0.6, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.4 * w.height + 0.25 * soft + 0.1 * fine))
