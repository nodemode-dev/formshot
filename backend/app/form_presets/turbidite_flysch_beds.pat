# Flysch beds, 5 m across: grey sandstone ribs and soft dark shale in turn, thick and thin, jointed blocks missing here and there
eroded = 0.6       # how far the shale has washed out
@pixel(units=1, out="h hard id grade")
def strata(x, y):
    Y = y + 0.035 * noise(x, y, 0.9, 0.9, 151) + 0.003 * fbm(x, y, 0.05, 0.05, 152)
    n = 9
    p = Y * n
    k = floor(p)
    f = p - k
    m = k % n
    c = 0.28 + 0.5 * rnd(m, 1, 153)
    hard = smoothstep(f, 0, 0.05) * smoothstep(f, c, c - 0.06)
    q = 6 + floor(7 * (1 - c))
    s = (x + 0.02 * noise(x, y, 0.2, 0.05, 154)) * q + rnd(m, 2, 153)
    j = floor(s)
    g = abs(s - round(s)) / q
    gone = smoothstep(rnd(j % q, m, 155), 0.13, 0.12)
    blk = rnd(j % q, m, 156)
    crack = smoothstep(g, 0.0045, 0.001)
    h = hard * (0.72 + 0.2 * blk - 0.5 * gone) - 0.25 * hard * crack
    h = max(h, 0.18 + 0.12 * f)
    return h, hard * (1 - gone) * (1 - crack), 1 + m * 16 + j % q, f / c
s    = strata()
fis  = aniso_noise(scale=(16, 150), octaves=4, gain=0.7, seed=158)
b_   = broken_plates(size=0.06, smallest=0.006, stretch=3, amount=0.8, small=0.7, seed=159)
d    = fine_detail(id=s.id, size=0.025, specks=0.4, pits=0.35, cracks=0.3, seed=160)
sst  = palette(id=s.id, colors=[(0, "#9c9282"), (0.5, "#b0a48f"), (0.8, "#a5865f"), (1, "#8b8578")], size=0.14, seed=161) * (0.5 + d.tone)
shl  = mix("#47474a", "#6c6a67", 0.5 * fis + 0.5 * d.tone)
h    = s.h * (0.55 + 0.7 * eroded) + 0.12 * b_.height * (1 - s.hard) + 0.03 * fis * (1 - s.hard)
material(relief=0.05, tile_size=5, base=surface(albedo=mix(shl, sst, s.hard), roughness=0.92, height=h + 0.04 * d.height))
