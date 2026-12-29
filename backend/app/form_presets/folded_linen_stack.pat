# Stack of folded cloths, 40 cm across: folded edges of napkins and towels piled up, rounded folds in white, sage, clay and stripes, linen cupboard
loose = 0.4        # how untidy the pile is
rows_ = [0, 9, 17, 28, 36, 47, 55, 66, 74, 84, 92]
@pixel(units=100, out="h_ id f lay")
def pile_(x, y):
    v = y + 1.6 * loose * noise(x, y, 45, 20, 981) + 0.6 * loose * noise(x, y, 14, 14, 982)
    v = v % 100
    me, a, b = 0, 0, 100
    for k, r0 in enumerate(rows_):
        if v >= r0:
            me, a = k, r0
    b = 100
    if me < 10:
        b = rows_[me + 1]
    n = 2 + floor(3 * rnd(me, 1, 983))
    t = (v - a) / (b - a)
    l = floor(t * n)
    f = t * n - l
    z = sqrt(max(1 - ((f - 0.5) / 0.52) ** 2, 0))
    big = sqrt(max(1 - ((t - 0.5) / 0.51) ** 2, 0))
    return (0.35 + 0.65 * big) * (0.45 + 0.55 * z) - 0.08 * rnd(me, 2, 983), 1 + me, f, t
p    = pile_()
gx, gy = aniso_noise(scale=(380, 50), octaves=3, gain=0.8, seed=183), aniso_noise(scale=(50, 380), octaves=3, gain=0.8, seed=803)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=441)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=67)
yarn = 0.45 * gx + 0.45 * gy + 0.1 * fine
r    = tile_random(p.id, seed=461).value
q    = tile_random(p.id, seed=841).value
st   = waves(shape="square", freq=(26, 0), softness=0.08) * (q > 0.62)
col  = ramp(r, [(0, "#e9e4d8"), (0.3, "#93a288"), (0.5, "#c98a68"), (0.68, "#d9cbb0"), (0.85, "#7f94a6")], interpolation="constant")
body = mix(col, "#f0ece2", st * 0.75) * (0.62 + 0.3 * yarn + 0.2 * soft) * (0.4 + 0.6 * p.h_.smoothstep(0.05, 0.6))
material(relief=0.03, tile_size=0.4, base=surface(albedo=body, roughness=0.9, height=p.h_ + 0.05 * yarn + 0.03 * soft))
