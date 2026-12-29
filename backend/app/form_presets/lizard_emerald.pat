# Lizard skin, 15 cm across: bead-like scales in rings, emerald with dark speckle, bigger along one stripe
@pixel(units=1, out="height id big")
def beads(x, y):
    best, me, bg = 0, 0, 0
    j = floor(y * 44)
    for k in range(3):
        jj = j + k - 1
        jw = (jj + 44) % 44
        off = 0.5 * (jw % 2)
        i = floor(x * 40 - off)
        for m in range(2):
            ii = i + m
            px, py = x * 40 - off - ii - 0.5 + 1 - 1, y * 44 - jj - 0.5
            r = hypot(px / 0.55, py / 0.6)
            if r < 1:
                h = sqrt(1 - r * r)
                if h > best:
                    best, me = h, 1 + (ii + 40) % 40 + 40 * jw
    return best, me, 0.5 + 0.5 * cos(6.2832 * 2 * x)
s    = beads()
r, q = tile_random(s.id, seed=2).value, tile_random(s.id, seed=3).value
mark = fbm(freq=8, octaves=6, gain=0.68, seed=4)
speck = 0.35       # share of dark scales
dark = (mark + 0.35 * q - 0.82 + 0.4 * speck).smoothstep(0, 0.06)
col  = mix(ramp(0.6 * r + 0.4 * s.big, [(0, "#1c5a3a"), (0.5, "#2f8a55"), (1, "#8fc46a")]), "#16261d", dark * 0.85)
fine = fbm(freq=128, octaves=4, gain=0.9, seed=5)
material(relief=0.012, tile_size=0.15, base=surface(albedo=col * (0.35 + 0.65 * s.height.smoothstep(0.1, 0.6)) * (0.8 + 0.4 * fine), roughness=0.32 + 0.12 * fine, height=0.9 * s.height + 0.1 * r))
