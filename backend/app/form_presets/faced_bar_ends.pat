# Faced bar ends, 25 cm across: round steel and brass bars stacked end on, a lathe spiral on every face, a pip in the middle, dark gaps
brass_ = 0.3       # share of brass bars
@pixel(units=7, out="height id ring r")
def form(x, y):
    q = 7 / 8
    best, me, rg, rr = 0, 0, 0, 9
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2)
        for n in range(3):
            i = floor(x - o) + n - 1
            dx, dy = x - i - o - 0.5, (y - (j + 0.5) * q)
            r = hypot(dx, dy)
            if r < 0.485:
                me = 1 + (i + 7) % 7 + 7 * ((j + 16) % 16 % 8)
                a = atan2(dy, dx) / 6.2832 + rnd(me, 1, 832)
                t = r * 22 + a
                z = 0.5 + 0.5 * rnd(me, 2, 839) + 0.05 * abs(2 * (t - floor(t)) - 1)
                z += (dx * (rnd(me, 3, 846) - 0.5) + dy * (rnd(me, 4, 853) - 0.5)) * 0.12
                z -= 0.16 * smoothstep(r, 0.44, 0.485)
                z += 0.05 * smoothstep(r, 0.05, 0.02)
                best, rg, rr = z, abs(2 * (t - floor(t)) - 1), r
    return best, me, rg, rr
m    = form()
r, s = tile_random(m.id, seed=860).value, tile_random(m.id, seed=867).value
on   = m.height.threshold(0.2)
fine = fbm(freq=110, octaves=3, gain=0.9, seed=874)
rusty = (fbm(freq=9, octaves=8, gain=0.7, seed=881) + 0.3 * s - 0.72).smoothstep(0, 0.12) * on
bar  = mix(mix("#a5a8aa", "#d6d8d9", 0.5 * m.ring + 0.3 * s + 0.2 * fine), mix("#c49c4c", "#ecd08c", 0.5 * m.ring + 0.5 * s), (brass_ - r).threshold(0))
material(relief=0.035, tile_size=0.25, base=surface(albedo=mix(mix("#2b2927", bar, on), "#8a6244", rusty * 0.6), metallic=on, roughness=mix(0.8, 0.2 + 0.16 * m.ring + 0.12 * s + 0.2 * rusty, on), height=m.height))
