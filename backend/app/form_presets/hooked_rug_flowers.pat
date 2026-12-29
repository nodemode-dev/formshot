# Hooked rug with flowers, 70 cm across: folk art tulips and round blooms on black, curling loops of cut wool strips, old new england hearth rug
worn   = 0.15       # trodden flat
abrash = 0.25      # uneven dye from row to row
@pixel(units=64, out="color height id")
def field(x, y):
    i, j = floor(x), floor(y)
    p, q = x + 0.9 * noise(x, y, 6, 6, 51), y + 0.9 * noise(x, y, 6, 6, 52)
    c = "#34302f"
    u, w = p % 32 - 16, (q + 16 * (floor(p / 32) % 2)) % 32 - 16
    r, t = hypot(u, w + 5), atan2(w + 5, u)
    if abs(u - 2 * sin(w * 0.25)) < 0.9 and w > 0:
        c = "#7f8f55"
    if hypot((u - 6) * 0.8 + (w - 7) * 0.6, ((w - 7) * 0.8 - (u - 6) * 0.6) * 2.4) < 6:
        c = "#6b7f4a"
    if hypot((u + 5) * 0.8 - (w - 9) * 0.6, ((w - 9) * 0.8 + (u + 5) * 0.6) * 2.4) < 5.5:
        c = "#90a068"
    e = 7.6 + 1.5 * cos(5 * t + 0.6)
    if r < e:
        c = "#b8493f"
    if r < e - 2.2:
        c = "#dd9a7c"
    if r < 3.4:
        c = "#e2b64f"
    if r < 1.6:
        c = "#8a3a35"
    s = hypot(p % 32 - 0, 0)
    a, b = (p + 16) % 32 - 16, (q + 16 * (floor((p + 16) / 32) % 2) + 0) % 32 - 16
    if hypot(a, b) < 2.8 and hypot(u, w + 5) > 10:
        c = "#8fa3b0" if hypot(a, b) > 1.2 else "#e6d9ba"
    a, b = x - i - 0.5 + 0.25 * (rnd(i, j, 3) - 0.5), y - j - 0.5 + 0.25 * (rnd(i, j, 4) - 0.5)
    z = sqrt(max(1 - 3.6 * a * a - 2.6 * b * b, 0)) * (0.75 + 0.25 * rnd(i, j, 5))
    return c, z, 1 + i + 64 * j
k    = field()
r    = tile_random(k.id, seed=249).value
fuzz = fbm(freq=145, octaves=5, gain=1.0, seed=627)
dye  = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=301)
soft = warp(fbm(freq=3, octaves=8, gain=0.66, seed=591), amount=0.04, freq=6, octaves=3, seed=626)
bare = (soft - 0.82 + 0.45 * worn).smoothstep(0, 0.14)
wool = k.color * (0.5 + 0.25 * k.height + 0.4 * fuzz + 0.18 * r + abrash * (dye - 0.5) * 1.6)
material(relief=0.02, tile_size=0.7, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.55), roughness=0.95 + 0.04 * fuzz, height=(0.6 * k.height + 0.2 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
