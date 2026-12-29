# Interlaced ribbon wall panel, 1.4 m across: broad ribbons passing over and under each other on the slant, carved plaster relief, cream
relief_depth = 0.6 # how deep the relief is
dust = 0.3         # dust in the hollows
@pixel(units=4, out="h1 id e")
def lay(x, y):
    u, v = x + y, x - y + 8
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    over = (i + j) % 2
    s, t = a, b
    if over == 1:
        s, t = b, a
    g = 0.5 + 0.42 * cos(3.14159265 * t)
    w1 = smoothstep(0.42 - abs(s), 0, 0.03)
    w2 = smoothstep(0.42 - abs(t), 0, 0.03)
    groove = smoothstep(0.03 - abs(abs(s) - 0.26), 0, 0.025)
    other = 0.5 - 0.42 * cos(3.14159265 * s)
    h = max(w1 * (g - 0.10 * groove), w2 * other * 0.9)
    q = floor(i / 4)
    return h, 1 + i - 4 * q + 4 * ((j - 4 * q + 80) % 8), 1
w    = lay()
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=1061)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=1062)
own  = tile_random(w.id, seed=1063).value
seam = w.e.smoothstep(0.012, 0.004)
wall = mix("#cfc2a8", "#e2d7c0", 0.5 * soft + 0.5 * w.h1) * (0.7 + 0.6 * d.tone) * (0.94 + 0.12 * own)
low  = 1 - cavity(w.h1, radius=0.02, strength=5)
wall = mix(wall, "#94836a", (dust * (0.6 * low + 0.7 * soft.smoothstep(0.45, 0.75))).clamp(0, 0.8))
wall = mix(wall, "#4c4841", 0.75 * seam)
material(relief=0.075, tile_size=1.4, base=surface(albedo=wall, roughness=0.8, height=(0.25 + 0.75 * relief_depth) * w.h1 - 0.12 * seam + 0.02 * d.height))
