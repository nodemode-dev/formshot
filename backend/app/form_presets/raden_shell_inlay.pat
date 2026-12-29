# Shell-inlaid lacquer, 15 cm across: raden, slips of abalone set in black lacquer as a net of hexagon blossoms, green, pink and blue fire
fire = 0.6         # strength of the shell colours
@pixel(units=7, out="on id u")
def form(x, y):
    q = 7 / 8
    best, me, uu = 0, 0, 0
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2)
        for n in range(3):
            i = floor(x - o) + n - 1
            c = (i + 7) % 7 + 7 * ((j + 16) % 16 % 8)
            dx, dy = x - i - o - 0.5, (y - (j + 0.5) * q) * 0.99
            r, t = hypot(dx, dy), atan2(dy, dx) / 6.2832 + 0.0833
            s = floor(t * 6)
            a = (fract(t * 6) - 0.5) * 1.0472
            u, v = r * cos(a), r * sin(a)
            p = (u - 0.215) / 0.15
            w = 0.085 * (1 - p * p)
            e = w - abs(v)
            if e > 0 and abs(p) < 1:
                best, me, uu = smoothstep(e, 0, 0.012), 1 + c * 7 + (s + 6) % 6, u
            if r < 0.045:
                best, me, uu = smoothstep(r, 0.045, 0.035), 1 + c * 7 + 6, 0
            t2 = t + 0.0833
            a2 = (fract(t2 * 6) - 0.5) * 1.0472
            u2, v2 = r * cos(a2), r * sin(a2)
            d = hypot(v2, u2 - 0.42)
            if d < 0.04:
                best, me, uu = smoothstep(d, 0.04, 0.03), 700 + c * 7 + (s + 6) % 6, 0
    return best, me, uu
m    = form()
on   = m.on.threshold(0.5)
r, s = tile_random(m.id, seed=451).value, tile_random(m.id, seed=458).value
wave = warp(aniso_noise(scale=(10, 60), octaves=4, gain=0.6, seed=465), amount=0.04, freq=6, octaves=2, seed=472)
shell = ramp((r + 1.3 * wave).fract(), [(0, "#6fd0b4"), (0.2, "#8fd6e0"), (0.4, "#8fa6e6"), (0.58, "#d99ad0"), (0.76, "#f0b8b0"), (0.9, "#c9e6a0"), (1, "#6fd0b4")])
soft = fbm(freq=4, octaves=5, gain=0.55, seed=479)
crk  = (0.03 - abs(wave - 0.5)).smoothstep(0, 0.02) * (s - 0.6).threshold(0)
material(relief=0.0008, tile_size=0.15, base=surface(albedo=mix(mix("#1f1e21", "#2c2a2e", soft), mix("#dfe3e0", shell, 0.35 + fire) * (0.85 + 0.25 * wave) * (1 - 0.4 * crk), on), metallic=0, roughness=mix(0.05 + 0.03 * soft, 0.14 + 0.08 * wave, on), height=0.5 + 0.04 * on + 0.05 * soft))
