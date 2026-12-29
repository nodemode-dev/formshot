# Cup and ring stone, 1.5 m across: prehistoric rock art pecked into bare grey rock: small bowls with rings round them and a groove leading out

clear = 0.6        # how clear the old marks still are
@pixel(units=3, out="cut")
def cups(x, y):
    ct = 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 6) % 3, (j + 6) % 3
            if rnd(u, v, 1528) < 0.9:
                me = 1 + u + 3 * v
                px, py = x - i - 0.5 - 0.55 * (rnd(u, v, 1525) - 0.5), y - j - 0.5 - 0.55 * (rnd(u, v, 1526) - 0.5)
                an = 6.2832 * rnd(u, v, 1527)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                n = 2 + floor(4 * rnd(u, v, 1521))
                sp = 0.075
                r = hypot(px, py) * (1 + 0.06 * noise(x, y, 0.6, 0.6, 1522)) + 0.012 * noise(x, y, 0.2, 0.2, 1523)
                th = atan2(qy, qx)
                ct = max(ct, 1.0 * smoothstep(r, 0.055, 0.01))
                k = round(r / sp)
                if k > 0 and k < n:
                    ct = max(ct, smoothstep(abs(r - k * sp), 0.024, 0.006) * smoothstep(abs(th), 0.1 + 0.03 / r, 0.16 + 0.03 / r) * 0.8)
                if qx > 0 and qx < sp * (n + 1.2):
                    ct = max(ct, 0.75 * smoothstep(abs(qy + 0.02 * noise(x, y, 0.3, 0.3, 1524)), 0.022, 0.006))
    return ct
c = cups()
extra = scatter(count=26, size=0.011, scale=(0.5, 1), profile="dome", outline="natural", seed=1531)
swell = fbm(freq=2, octaves=7, gain=0.52, seed=1532)
crack = fractures(mode="network", scale=3, width=0.004, wiggle=0.6, branches=0.5, seed=1533).depth
d = fine_detail(size=0.025, specks=0.6, pits=0.35, seed=1534)
rock_ = palette(colors=[(0, "#7f7e78"), (0.4, "#92908a"), (0.7, "#6c6c69"), (0.9, "#9b8f72")], size=0.2, seed=1535) * (0.58 + 0.84 * d.tone)
stone = mix(rock_, "#b1aca0", 0.3 * max(c, extra))
stone = mix(stone, "#3f3d38", 0.6 * crack)
material(relief=0.045, tile_size=1.5, base=surface(albedo=stone, roughness=0.86 + 0.1 * d.tone, height=0.3 + 0.75 * swell - (0.15 + 0.45 * clear) * max(c, 0.8 * extra) + 0.09 * d.height - 0.15 * crack))
