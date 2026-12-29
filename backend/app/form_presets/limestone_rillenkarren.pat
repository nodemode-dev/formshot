# Rillenkarren, 1.5 m across: grey limestone grooved by rain into close parallel flutes with razor crests, like a frozen curtain
@pixel(units=1, out="ph a")
def flu(x, y):
    c, s = 0, 0
    b = 1.6 * noise(x, y, 0.25, 0.25, 181)
    for i, j, w, p in ((15, 1, 1, 0.1), (16, 0, 0.6, 0.5), (14, 0, 0.55, 0.8), (17, -1, 0.35, 0.3)):
        q = 6.28318 * (i * x + j * y + p) + b
        c += w * cos(q)
        s += w * sin(q)
    return atan2(s, c) / 6.28318 + 0.5, hypot(c, s)
sharp = 0.6        # how sharp the crests are
f    = flu()
v    = abs(f.ph * 2 - 1)
flute = mix(v * v, v.pow(4), sharp) * f.a.smoothstep(0.02, 0.5)
big  = warp(waves(shape="sine", freq=(1, 2)), amount=0.12, freq=3, octaves=3, seed=182)
cusp = 1 - warp(fbm(freq=16, octaves=3, gain=0.5, mode="ridged", seed=183), amount=0.03, freq=6, octaves=2, seed=184)
d    = fine_detail(size=0.02, specks=0.25, pits=0.4, cracks=0.2, seed=185)
crk  = fractures(mode="lines", count=3, angle=15, angle_spread=60, width=0.004, wiggle=0.5, branches=0.4, seed=186).depth
st   = ramp(0.6 * flute + 0.4 * d.tone, ["#7d8082", "#a0a29f", "#c6c4bc", "#dcd9d0"]) * (0.72 + 0.5 * d.tone)
alg  = trickle(fbm(freq=9, octaves=4, gain=0.6, seed=187).smoothstep(0.58, 0.66), length=0.3, seed=188)
st   = mix(st, "#4a4d4b", alg * (1 - flute) * 0.55)
material(relief=0.07, tile_size=1.5, base=surface(albedo=mix(st, "#3c3b38", crk * 0.7), roughness=0.85, height=0.6 * flute + 0.45 * big + 0.12 * cusp - 0.3 * crk + 0.04 * d.height))
