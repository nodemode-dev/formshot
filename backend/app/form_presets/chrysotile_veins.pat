# Chrysotile in serpentine, 10 cm across: dark green serpentine crossed by veins of silky straw-green fibres that stand upright from wall to wall

wide = 0.5         # width of the fibre veins
@pixel(units=10, out="in_ fib side")
def vein_(x, y, k):
    best, fb, sd = -9, 0, 0
    for q in range(2):
        t = y / 2 + 0.25 * noise(x, y, 5, 5, 3621) + 0.10 * noise(x, y, 1.3, 1.3, 3622) + 0.05 * q
        if q == 1:
            t = y / 2.5 + x / 2.5 + 0.2 * noise(x, y, 4, 4, 3623) + 0.08 * noise(x, y, 1, 1, 3624)
        n = floor(t)
        f = t - n - 0.5
        m = (n + 40) % (5 if q == 0 else 4)
        w = (0.08 + 0.3 * k) * (0.35 + 0.65 * rnd(m, q, 3625)) * (1 + 0.5 * noise(x, y, 2, 2, 3626)) * (1 if q == 0 else 0.45)
        e = w - abs(f)
        if e > best:
            best, sd = e, f / max(w, 0.01)
            z = x + 0.35 * f * sin(6.2832 * y / 5) if q == 0 else x - y
            fb = noise(z, y, 0.05, 3, 3627 + q) + 0.6 * noise(z, y, 0.12, 3, 3629 + q)
    return best, fb, sd
v = vein_(k=wide)
d = fine_detail(size=0.02, specks=0.35, pits=0.08, seed=3631)
on = v.in_.smoothstep(0, 0.012)
cloud = warp(fbm(freq=6, octaves=7, gain=0.62, seed=3632), amount=0.04, freq=6, seed=3633)
net = fractures(mode="network", scale=16, width=0.003, wiggle=0.7, branches=0.8, seed=3634).depth
rock_ = ramp(cloud, [(0.28, "#1f2f25"), (0.45, "#34503c"), (0.6, "#547152"), (0.78, "#26352c")])
rock_ = mix(rock_, "#a5b88a", 0.45 * net)
silk = ramp(0.5 + 0.4 * v.fib + 0.12 * v.side, [(0.1, "#8f9360"), (0.4, "#c2c290"), (0.65, "#e3dfb9"), (0.9, "#efeedb")])
mid = (0.06 - abs(v.side - 0.1)).smoothstep(0, 0.05) * on
stone = mix(mix(rock_, silk, on), "#5f6a42", 0.5 * mid) * (0.78 + 0.44 * d.tone)
material(relief=0.008, tile_size=0.1, base=surface(albedo=stone, roughness=mix(0.32, 0.4 + 0.12 * v.fib, on) + 0.1 * d.tone, height=0.5 + 0.1 * d.height + on * (0.1 + 0.12 * v.fib)))
