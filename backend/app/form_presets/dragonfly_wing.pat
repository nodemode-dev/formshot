# Dragonfly wing, 3 cm across: clear membrane held in a net of dark veins, long struts and tiny panes, a brown wing mark
rainbow = 0.6      # rainbow film on the panes
@pixel(units=1, out="strut mark side")
def struts(x, y):
    v = y * 5 + 0.35 * sin(6.2832 * x) + 0.1 * noise(x, y, 0.4, 0.3, 1901)
    j = floor(v)
    f = abs(v - round(v))
    lead = (floor(v + 0.5) % 5 == 0)
    w = 0.028 + 0.05 * lead
    m = (j % 5 == 0) * smoothstep(abs(x - 0.55), 0.105, 0.1) * smoothstep(f, 0.03, 0.06)
    return sqrt(max(1 - (f / w) ** 2, 0)) * (0.6 + 0.4 * lead), m, f
s    = struts()
c1   = worley(scale=22, stretch=2, along="y", jitter=0.8, seed=1902)
c2   = worley(scale=36, jitter=0.85, seed=1903)
zone = fbm(freq=2, octaves=3, gain=0.4, seed=1904).threshold(0.5)
net  = mix((0.075 - c1.border).smoothstep(0, 0.05), (0.085 - c2.border).smoothstep(0, 0.055), zone)
r    = mix(tile_random(c1.id, seed=1905).value, tile_random(c2.id, seed=1906).value, zone)
film = fbm(freq=3, octaves=4, gain=0.5, seed=1907) + 0.12 * r
hue  = ramp(film, [(0.3, "#b8d3dc"), (0.45, "#d8dfc8"), (0.55, "#e6cfc8"), (0.65, "#c9c4e2"), (0.8, "#b9dcd2")])
pane = mix("#c9d2d0", hue, rainbow) * (0.82 + 0.2 * r)
vein = max(net * 0.75, s.strut)
col  = mix(pane, "#8a5a2c", s.mark * 0.9)
col  = mix(col, mix("#3a2a20", "#6b4a30", s.strut), vein.smoothstep(0.1, 0.5))
material(relief=0.02, tile_size=0.03, base=surface(albedo=col, roughness=0.1 + 0.25 * vein + 0.05 * r, height=0.35 * net + 0.8 * s.strut + 0.12 * r + 0.1 * s.mark))
