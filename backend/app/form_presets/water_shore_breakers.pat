# Shore breakers from above, 70 m across: rows of rolling surf over a sandy bar, white bore fronts, trailing foam veils, turquoise to sand
surf = 0.55        # how much foam is left behind the waves
@pixel(units=1, out="f front")
def bore(x, y):
    c = 0.035 * noise(x, 0.2, 0.4, 1, 141) + 0.02 * noise(x, y, 0.2, 0.5, 142) + 0.007 * fbm(x, y, 0.05, 0.05, 143, 4)
    p = (y + c) * 3
    k = floor(p)
    f = p - k
    s = 0.55 + 0.45 * rnd(k % 3, 1, 144)
    live = smoothstep(noise(x, (k % 3 + 0.5) / 3, 0.3, 0.33, 145), -0.55, -0.1)
    return f, live * s
s    = bore()

net  = 1 - warp(worley(scale=22, bend=0.3, seed=148).border, amount=0.03, freq=7, octaves=3, seed=149).smoothstep(0, 0.32)
net2 = 1 - warp(worley(scale=52, bend=0.3, seed=150).border, amount=0.02, freq=9, octaves=3, seed=151).smoothstep(0, 0.35)
fz   = fbm(freq=40, octaves=6, gain=0.75, seed=152)
b    = s.f
roll = b.smoothstep(0.82, 0.9) * b.smoothstep(1.0, 0.985) * s.front
trail_ = (0.5 - b).smoothstep(-0.1, 0.45) * s.front
fo   = max(roll * (0.75 + 0.5 * fz), (net * 0.6 + net2 * 0.5 + 0.55 * trail_ - 1.05 + 0.5 * surf).smoothstep(0, 0.3) * trail_)
fo   = fo.clamp()
deep = ramp(b + 0.15 * (fz - 0.5), [(0, "#b7bd9c"), (0.3, "#8fb5a2"), (0.6, "#4f9d9d"), (0.85, "#2f7f8c"), (1, "#a9bb9f")])
rip  = warp(waves(shape="sine", freq=(5, 40)), amount=0.03, freq=6, octaves=3, seed=153)
h    = 0.6 * b.smoothstep(0.3, 0.9) * b.smoothstep(1, 0.94) * (0.4 + 0.6 * s.front) + 0.05 * rip + 0.14 * fo * (0.6 + fz)
material(relief=0.03, tile_size=70, base=surface(albedo=mix(deep, "#eceeea", fo), roughness=0.07 + 0.5 * fo, height=h))
