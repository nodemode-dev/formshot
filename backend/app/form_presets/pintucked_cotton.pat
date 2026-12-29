# Pintucked cotton, 30 cm across: thin stitched tucks laid to the left and to the right in blocks, then crossed so that they wave, white shirt front
tuck = 0.6         # height of the tucks
@pixel(units=24, out="h_ side st")
def tk(x, y):
    turn = sin(6.2832 * y / 6)
    lay_ = turn / sqrt(0.12 + turn * turn)
    i = floor(x)
    f = x - i
    c = 0.5 + 0.26 * lay_
    z = 0
    if f < c:
        z = (f / c) ** (1 + 0.8 * lay_)
    else:
        z = ((1 - f) / (1 - c)) ** (1 - 0.8 * lay_ * 1)
    st = smoothstep(abs(turn), 0.1, 0.05) * smoothstep(abs(x * 3 - floor(x * 3) - 0.5), 0.36, 0.26)
    return z, 0.5 + 0.5 * lay_, st
p    = tk()
gx, gy = aniso_noise(scale=(460, 50), octaves=3, gain=0.8, seed=888), aniso_noise(scale=(50, 460), octaves=3, gain=0.8, seed=341)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=164)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=252)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
body = mix("#c4c6ca", "#efeeea", (0.62 * p.h_ + 0.38 * yarn).clamp()) * (0.96 + 0.06 * soft)
body = mix(body, "#9aa3b0", p.st * 0.6)
material(relief=0.011, tile_size=0.3, base=surface(albedo=body, roughness=0.8 + 0.08 * fine, height=tuck * p.h_ + 0.05 * yarn + 0.05 * soft - 0.1 * p.st))
