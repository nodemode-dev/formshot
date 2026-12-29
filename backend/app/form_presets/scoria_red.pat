# Red scoria, 15 cm across: rust-red cinder full of round gas holes, big ones with small ones in their walls, sharp crumbs between

rust = 0.6         # red against black
@pixel(units=9, out="deep")
def holes(x, y):
    dp = 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 18) % 9, (j + 18) % 9
            me = 1 + u + 9 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 434) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 435) - 0.5)
            an = 6.2832 * rnd(u, v, 436)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r0 = 0.12 + 0.42 * rnd(u, v, 431) ** 1.6
            r = (hypot(qx, qy * (1 + 0.5 * rnd(u, v, 432))) + 0.09 * fbm(x, y, 0.35, 0.35, 433, 4)) / r0
            if r < 1:
                dp = max(dp, sqrt(1 - r * r) * (0.5 + 0.5 * r0 / 0.54))
    return dp
h1 = holes()
w = worley(scale=34, bend=0.35, seed=438)
h2 = (0.42 - w.f1).smoothstep(0, 0.3) * (tile_random(w.id, seed=439).value > 0.35)
w3 = worley(scale=95, bend=0.3, seed=440)
h3 = (0.4 - w3.f1).smoothstep(0, 0.3)
d = fine_detail(size=0.03, specks=0.5, pits=0.4, seed=441)
lump = fbm(freq=6, octaves=8, gain=0.68, seed=442)
high = 0.62 + 0.3 * lump - 0.62 * h1.deep - 0.2 * h2 - 0.07 * h3 + 0.06 * d.height
hue = palette(colors=[(0, "#6e2f24"), (0.4, "#8c4230"), (0.65, "#54282a"), (0.85, "#a35c3c")], size=0.25, seed=443)
black = mix("#2f2b2b", "#4a4341", d.tint)
stone = mix(black, hue, (rust * 1.3 + lump - 0.75).smoothstep(0, 0.25)) * (0.5 + 0.9 * d.tone) * (1 - 0.5 * h1.deep)
material(relief=0.07, tile_size=0.15, base=surface(albedo=stone, roughness=0.88 + 0.1 * d.tone, height=high))
