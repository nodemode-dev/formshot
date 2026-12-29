# Botryoidal malachite, 10 cm across: raw malachite as it grew: heaps of velvety green bubbles, large and small, the broken ones showing their rings

broken_ = 0.35     # bubbles broken open
@pixel(units=6, out="high id z cut")
def ball(x, y):
    best, who, zz, ct = -9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            me = 1 + u + 6 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 3567) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 3568) - 0.5)
            r0 = 0.4 + 0.42 * rnd(u, v, 3561) ** 1.4
            r = hypot(px, py) * (1 + 0.04 * noise(x, y, 0.5, 0.5, 3562))
            if r < r0:
                dome = sqrt(r0 * r0 - r * r)
                h = 0.3 * rnd(u, v, 3563) + dome
                cap = r0 * (0.55 + 0.25 * rnd(u, v, 3564))
                op = rnd(u, v, 3565) < broken_ and dome > cap
                if op:
                    h = 0.3 * rnd(u, v, 3563) + cap + 0.03 * noise(x, y, 0.15, 0.15, 3566)
                if h > best:
                    best, who, zz, ct = h, me, (hypot(r, cap) if op else r0), 1 if op else 0
    return max(best, 0), who, zz, ct
b = ball()
own = tile_random(b.id, seed=3572).value
small = worley(scale=48, seed=3573)
d = fine_detail(size=0.02, specks=0.3, pits=0.06, seed=3574)
ring = 0.5 + 0.5 * sin(6.2832 * b.z * 13)
thin = 0.5 + 0.5 * sin(6.2832 * b.z * 37)
face = ramp(0.6 * ring + 0.3 * thin, ["#0f4433", "#23805c", "#5fb88c", "#a5dcb8"])
velvet = mix("#17553f", "#3f9d72", 0.4 * own + 0.6 * b.high.clamp()) * (0.8 + 0.4 * fbm(freq=60, octaves=4, gain=0.8, seed=3575))
stone = mix(velvet, face, b.cut)
stone = mix(stone, "#6a4a2c", (b.id == 0) * 0.8) * (0.76 + 0.48 * d.tone)
material(relief=0.15, tile_size=0.1, base=surface(albedo=stone, roughness=mix(0.42, 0.16, b.cut) + 0.12 * d.tone, height=0.1 + b.high + 0.02 * (1 - small.f1) * (1 - b.cut) + 0.012 * d.height))
