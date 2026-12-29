# Longitudinal dunes, 1000 m across: endless red sand ridges that join like tuning forks, pale clay pans and dark scrub in the lanes
@pixel(units=1, out="ph a")
def ridge(x, y):
    c, s = 0, 0
    b = 1.2 * noise(x, y, 0.333, 0.333, 101)
    for i, j, w, p in ((1, 7, 1, 0.2), (0, 8, 0.75, 0.5), (2, 6, 0.5, 0.9), (-1, 8, 0.4, 0.1)):
        q = 6.28318 * (i * x + j * y + p) + b
        c += w * cos(q)
        s += w * sin(q)
    return atan2(s, c) / 6.28318 + 0.5, hypot(c, s)
lanes = 0.5        # width of the flat lanes
r    = ridge()
c    = (1 - abs(r.ph * 2 - 1)) * r.a.smoothstep(0.02, 0.5)
up   = (c - 0.15 - 0.4 * lanes).clamp() * 1.7
nod  = fbm(freq=20, octaves=3, gain=0.5, mode="ridged", seed=102)
soft = fbm(freq=6, octaves=8, gain=0.66, seed=103)
sand = fbm(freq=100, octaves=5, gain=0.95, seed=104)
h    = up + 0.14 * nod * up.smoothstep(0, 0.3)
on   = up.smoothstep(0, 0.12)
pan  = ((soft - 0.58) * (1 - on)).smoothstep(0, 0.03)
bush = scatter(density=(1 - on * 0.8) * (1 - pan), count=2600, size=0.0045, scale=(0.3, 1), rough=0.8, seed=105).height
lane = mix(mix("#a4683f", "#b98055", soft), "#dcc8a8", pan)
col  = mix(lane, mix("#b4512b", "#cf7443", up.clamp()), on) * (0.72 + 0.45 * sand)
material(relief=0.045, tile_size=1000, base=surface(albedo=mix(col, "#5a5436", bush.smoothstep(0.2, 0.5) * 0.75), roughness=0.94, height=h + 0.02 * bush + 0.015 * sand))
