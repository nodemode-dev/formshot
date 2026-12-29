# Deep ocean swell, 90 m across: long rounded hills of indigo water far from land, silky wind texture on their backs
@pixel(units=1, out="ph a")
def sw(x, y):
    c, s = 0, 0
    b = 1.6 * noise(x, y, 0.5, 0.5, 171)
    for i, j, w, p in ((1, 4, 1, 0.1), (0, 5, 0.34, 0.6), (2, 4, 0.24, 0.3), (1, 5, 0.2, 0.9)):
        q = 6.28318 * (i * x + j * y + p) + b
        c += w * cos(q)
        s += w * sin(q)
    return atan2(s, c) / 6.28318 + 0.5, hypot(c, s)
swell_ = 0.6       # height of the swell
s    = sw()
c    = 1 - abs(s.ph * 2 - 1).smoothstep(0, 1)
hill = c * s.a.smoothstep(0, 1.4)
r1   = warp(waves(shape="sine", freq=(11, 37)), amount=0.05, freq=4, octaves=3, seed=172)
r2   = warp(aniso_noise(scale=(24, 90), octaves=4, gain=0.55, seed=173), amount=0.03, freq=5, octaves=3, seed=174)
stk  = warp(aniso_noise(scale=(4, 22), octaves=5, gain=0.6, seed=175), amount=0.04, freq=3, octaves=3, seed=176)
gl   = (stk - 0.6).smoothstep(0, 0.12) * r2.smoothstep(0.42, 0.6) * hill
h    = swell_ * hill + 0.035 * r1 + 0.1 * r2
col  = ramp(hill * 0.8 + 0.2 * r2, [(0, "#1f2b4c"), (0.4, "#27416c"), (0.75, "#37618c"), (1, "#5a8aa8")])
material(relief=0.04, tile_size=90, base=surface(albedo=mix(col, "#b9cdd6", gl * 0.4), roughness=0.07 + 0.15 * gl, height=h))
