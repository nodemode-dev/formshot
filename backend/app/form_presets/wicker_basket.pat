# Willow basketwork, 40 cm across: round rods in front of and behind upright stakes, two browns of peeled and unpeeled willow
unpeeled = 0.35    # share of dark unpeeled rods
@pixel(units=12, out="height id stake along")
def rods(x, y):
    j = floor(y * 2)
    b = y * 2 - j - 0.5
    phase = x + (j % 2)
    s = cos(3.14159 * phase)
    round_ = sqrt(max(1 - (b / 0.52) ** 2, 0))
    front = 0.5 + 0.5 * s
    h = round_ * 0.45 + 0.5 * front
    i = floor(x + 0.5)
    a = x + 0.5 - i - 0.5
    st = 0
    if abs(a) < 0.17:
        st = 0.42 + 0.25 * sqrt(1 - (a / 0.17) ** 2)
    if st > h:
        return st, 400 + (i % 12), 1, y
    return h * (0.25 + 0.75 * smoothstep(round_, 0.0, 0.5)), 1 + j, 0, x
r_   = rods()
r, s = tile_random(r_.id, seed=2).value, tile_random(r_.id, seed=3).value
fib  = aniso_noise(scale=(8, 256), octaves=4, gain=0.7, seed=4)
d    = fine_detail(id=r_.id, size=0.03, specks=0.35, pits=0.15, cracks=0.2, seed=5)
pale = mix("#a87c4a", "#d2aa72", 0.5 * r + 0.5 * fib)
dark = mix("#5c3a22", "#86603b", 0.5 * r + 0.5 * fib)
rod  = mix(pale, dark, (unpeeled - s).smoothstep(0, 0.02)) * (0.55 + 0.9 * d.tone)
material(relief=0.026, tile_size=0.4, base=surface(albedo=rod * (0.35 + 0.65 * r_.height.smoothstep(0.1, 0.6)), roughness=0.5 + 0.2 * d.tone, height=0.95 * r_.height + 0.02 * fib))
