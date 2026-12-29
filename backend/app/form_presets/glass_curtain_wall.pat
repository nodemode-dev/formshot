# Glass curtain wall, 9 m across: office tower front, tall panes that mirror a broken sky, thin mullions and darker bands at every floor
cloud = 0.6        # clouds in the reflection
lights = 0.12      # lit offices
@pixel(units=6, out="fr id span lx")
def lay(x, y):
    x, y = (x + 0.5) % 6, (y + 1.2) % 6
    v = y / 2
    j = floor(v)
    f = (v - j) * 2
    i = floor(x)
    a = x - i
    s = f < 0.55
    e = min(min(a, 1 - a), min(abs(f - 0.55), min(f, 2 - f)))
    return smoothstep(e, 0.028, 0.02), 1 + i + 6 * j + 40 * s, s, a - 0.5
w    = lay()
own  = tile_random(w.id, seed=1631).value
tilt = tile_random(w.id, seed=1632).value
@pixel(units=6, out="sky")
def mirror1(x, y, own, tilt):
    u = x + 1.3 * (own - 0.5) + 0.10 * sin(6.2831853 * y / 2 + 6 * tilt)
    v = y + 1.1 * (tilt - 0.5) + 0.08 * sin(6.2831853 * x)
    return 0.5 + 0.5 * fbm(u, v, 3.2, 1.7, 9, 6, 0.55)
m    = mirror1(own=own, tilt=tilt)
sky  = ramp(m, [(0.2, "#27404f"), (0.42, "#4a6d80"), (0.55, "#7f9fae"), (0.7, "#c3d0d3"), (0.9, "#e2e6e4")])
deep = ramp(m, [(0.2, "#22343f"), (0.6, "#48646f"), (0.9, "#7c97a0")])
pane = mix(deep, sky, cloud)
lit  = (tile_random(w.id, seed=1633).value - 1 + lights).smoothstep(0, 0.01) * (1 - w.span)
pane = mix(pane, mix("#8f7a55", "#cdb98c", 0.5 + w.lx), 0.55 * lit)
pane = mix(pane, "#2d3f47", 0.62 * w.span)
d    = fine_detail(size=0.02, specks=0.3, seed=1634)
wall = mix(pane, "#8f9698" * (0.7 + 0.6 * d.tone), w.fr)
material(relief=0.012, tile_size=9, base=surface(albedo=wall, roughness=mix(0.06 + 0.06 * own, 0.4, w.fr), height=0.4 + 0.6 * w.fr + 0.04 * (own - 0.5) * w.lx))
