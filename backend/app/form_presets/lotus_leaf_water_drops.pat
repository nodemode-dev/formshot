# Lotus leaf with drops, 40 cm across: powdery blue-green leaf with ribs raying from the navel, round quicksilver beads of water rolling on it
drops = 0.5        # how much water
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=4, out="rib net cup navel")
def star(x, y):
    best, nt, cu, nv = 9, 0, 0, 0
    r1, th1, r2 = 9, 0, 9
    for m in range(2):
        cx, cy = 1.2 + 2 * m, 1 + 2 * m
        dx, dy = x - cx, y - cy
        dx -= 4 * round(dx / 4)
        dy -= 4 * round(dy / 4)
        r = hypot(dx, dy)
        if r < r1:
            r2, r1, th1 = r1, r, atan2(dy, dx) + 0.3 * m
        elif r < r2:
            r2 = r
    k = th1 * 20 / 6.2832 + 0.06 * noise(x, y, 0.8, 0.8, 2821)
    g = abs(k - round(k))
    k2 = th1 * 40 / 6.2832 + 0.06 * noise(x, y, 0.8, 0.8, 2821)
    rib = smoothstep(g * r1 * 0.314, 0.03, 0.008) * smoothstep(r1, 0.05, 0.15)
    rib = max(rib, 0.7 * smoothstep(abs(k2 - round(k2)) * r1 * 0.157, 0.022, 0.006) * smoothstep(r1, 0.7, 0.8))
    k3 = r1 * 7 + 1.6 * g + 0.5 * noise(x, y, 0.4, 0.4, 2822)
    nt = 0.5 * smoothstep(abs(k3 - round(k3)), 0.12, 0.03)
    return rib, nt, smoothstep(r1, 0, 1.3), smoothstep(r1, 0.12, 0.08)
s    = star()
fine = worley(scale=60, bend=0.5, seed=2823)
mesh = (0.1 - fine.border).smoothstep(0, 0.08)
drop = scatter(count=95, shape="disc", size=0.062, scale=(0.06, 0.3 + 0.7 * drops), profile="dome", softness=1, outline="clean", evenness=0.3, value=(0.95, 1), seed=2824)
wet  = drop.height.smoothstep(0.02, 0.1)
bead = drop.height.pow(0.5) * tile_random(drop.id, seed=2825).value.levels(0, 1, out_lo=0.5, out_hi=1)
d    = fine_detail(size=0.02, specks=0.3, pits=0.1, seed=2826)
soft = fbm(freq=3, octaves=5, seed=2827)
leaf = mix("#4f8562", "#86b08a", 0.6 * soft + 0.4 * d.tint) * (0.78 + 0.35 * d.tone)
leaf = mix(mix(leaf, "#b9d0a4", max(s.rib * 0.7, max(s.net, 0.4 * mesh) * 0.35)), "#c9cf9a", s.navel)
shine = drop.height.smoothstep(0.7, 1)
water = mix(leaf * 0.42, "#e6f0ea", (1 - drop.height).pow(2) * 0.85 + 0.35 * shine)
material(relief=0.035 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix(leaf, water, wet), roughness=mix(0.72, 0.04, wet), height=0.3 + 0.2 * s.cup + 0.1 * s.rib + 0.03 * s.net + 0.02 * mesh * (1 - wet) + 0.55 * bead * wet))
