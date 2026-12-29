# Amazonite, 12 cm across: blue-green feldspar shot with white wavering threads in a slanted grid, split along flat steps

threads = 0.6      # strength of the white threads
@pixel(units=16, out="th cr step blk")
def spar(x, y):
    s = x + 0.5 * y + 0.18 * noise(x, y, 2.2, 2.2, 3241) + 0.08 * noise(x, y, 0.6, 0.6, 3242)
    f = s * 2 - floor(s * 2)
    n = (floor(s * 2) + 160) % 16
    w = 0.2 + 0.5 * rnd(n, 0, 3243) * (0.5 + 0.5 * noise(x, y, 2, 0.9, 3244)) + 0.15 * noise(x, y, 0.3, 0.3, 3245)
    th = smoothstep(w - abs(f - 0.5) * 1.6, 0, 0.16)
    t = y + 0.06 * noise(x, y, 1, 1, 3246)
    g = t * 1.0 - floor(t)
    cr = smoothstep(abs(g - 0.5), 0.05, 0.0) * smoothstep(noise(x, floor(t) * 3.0, 2, 1, 3247), 0.1, 0.4)
    a, b = floor(x / 4 + 0.12 * noise(x, y, 3, 3, 3248)), floor(y / 4 + 0.12 * noise(x, y, 3, 3, 3249))
    return th, cr, rnd((a + 8) % 4, (b + 8) % 4, 3250), 1 + (a + 8) % 4 + 4 * ((b + 8) % 4)
s = spar()
d = fine_detail(size=0.015, specks=0.3, pits=0.04, seed=3251)
cloud = fbm(freq=4, octaves=7, gain=0.6, seed=3252)
green = ramp(0.65 * cloud + 0.35 * s.step, [(0.2, "#2f8f86"), (0.42, "#4fb0a2"), (0.62, "#7cc8b8"), (0.85, "#a9dccb")])
stone = mix(green, "#ebeee6", threads * (0.9 * s.th + 0.6 * s.cr).clamp())
stone = stone * (0.94 + 0.1 * s.step) * (0.8 + 0.4 * d.tone)
material(relief=0.006, tile_size=0.12, base=surface(albedo=stone, roughness=0.18 + 0.12 * d.tone, height=0.4 + 0.25 * s.step + 0.05 * s.th + 0.07 * d.height))
