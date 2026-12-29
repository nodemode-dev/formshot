# Mined bramble leaf, 10 cm across: dark green leaf scribbled over by a leaf miner, pale widening tunnels with a thread of droppings inside

mines = 0.6        # how many tunnels
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="mine frass")
def scribble(x, y):
    best, fr = 0, 0
    for k in range(3):
        a = noise(x, y, 2.4, 2.4, 3101 + k) + 0.25 * noise(x, y, 0.9, 0.9, 3111 + k)
        b = noise(x, y, 3, 3, 3121 + k)
        on = smoothstep(b, 0.45 - 0.75 * mines, 0.5 - 0.75 * mines)
        gr = hypot(noise(x + 0.06, y, 2.4, 2.4, 3101 + k) - noise(x - 0.06, y, 2.4, 2.4, 3101 + k), noise(x, y + 0.06, 2.4, 2.4, 3101 + k) - noise(x, y - 0.06, 2.4, 2.4, 3101 + k)) / 0.12
        d = abs(a - 0.1 * k + 0.1) / max(gr, 0.25)
        w = 0.05 + 0.13 * smoothstep(b, 0.3 - 0.75 * mines, 1.0)
        m = smoothstep(d, w, w * 0.75) * on
        best = max(best, m)
        fr = max(fr, m * smoothstep(d, 0.035, 0.012) * smoothstep(noise(x, y, 0.09, 0.09, 3131), -0.3, 0.1))
    return best, fr
@pixel(units=6, out="vein puff")
def veined(x, y):
    a = abs(x - 3)
    v = (y + 0.7 * a - 0.04 * a * a + 0.06 * noise(x, y, 0.8, 0.8, 3141) + (0.35 * (1 - a / 3) if x > 3 else 0)) / 1.2
    g = abs(v - round(v)) * 1.2
    k = (a + 0.3 * g + 0.1 * noise(x, y, 0.5, 0.5, 3142)) * 2.6
    return max(max(smoothstep(a, 0.11, 0.04), 0.8 * smoothstep(g, 0.055, 0.02)), 0.5 * smoothstep(abs(k - round(k)), 0.09, 0.03)), smoothstep(g, 0, 0.5)
m    = scribble()
v    = veined()
c    = worley(scale=40, bend=0.5, seed=3143)
d    = fine_detail(size=0.02, specks=0.4, pits=0.2, seed=3144)
soft = fbm(freq=4, octaves=5, seed=3145)
leaf = mix(mix("#264a24", "#48743a", 0.5 * soft + 0.5 * v.puff), "#8a5a35", fbm(freq=6, octaves=5, seed=3146).smoothstep(0.66, 0.76) * 0.7) * (0.72 + 0.25 * c.border.smoothstep(0, 0.4) + 0.3 * d.tone)
leaf = mix(leaf, "#93ac6a", v.vein * 0.6)
tun  = mix("#c9c59a", "#e6e3c8", d.tone)
material(relief=0.016 * (0.5 + depth), tile_size=0.1, base=surface(albedo=mix(mix(leaf, tun, m.mine * 0.92), "#3a2a1c", m.frass * 0.85), roughness=0.42 + 0.2 * m.mine, height=0.4 + 0.25 * v.puff - 0.12 * v.vein + 0.08 * c.border.smoothstep(0, 0.4) + 0.14 * m.mine + 0.02 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
