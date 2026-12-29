# Tyre tread, 25 cm across: deep zigzag grooves, siped blocks, wear bars and little stones stuck between
worn = 0.35        # rounding of the block edges
@pixel(units=8, out="height id sipe")
def tread(x, y):
    z = 0.16 * (2 * abs(2 * (y - floor(y + 0.5))) - 1)
    u = x + z
    k = floor(u / 2)
    a = u - 2 * k
    v = y * 1.0 + 0.5 * (k % 2) + 0.18 * (a - 1)
    j = floor(v)
    b = v - j
    e = min(min(a, 2 - a) - 0.13, (min(b, 1 - b) - 0.06) * 1.0)
    sip = 0
    for q in (0.33, 0.66):
        sip = max(sip, smoothstep(abs(b - q - 0.03 * sin(a * 20)), 0.022, 0.01) * smoothstep(min(a, 2 - a), 0.28, 0.36))
    return smoothstep(e, 0, 0.03 + 0.1 * worn), 1 + (k + 4) % 4 + 4 * ((j + 8) % 8), sip
t    = tread()
r    = tile_random(t.id, seed=1).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, seed=2)
rub  = aniso_noise(scale=(6, 160), octaves=3, gain=0.7, seed=3)
st   = scatter(density=1 - t.height, count=170, size=0.012, scale=(0.4, 1), shape="pebble", seed=4)
on   = st.height.smoothstep(0.2, 0.45) * (1 - t.height).smoothstep(0.4, 0.8)
dirt = fbm(freq=6, octaves=8, gain=0.68, seed=5).smoothstep(0.4, 0.7) * (1 - 0.6 * t.height)
col  = mix(mix("#2a2a2b", "#454546", 0.6 * d.tone + 0.4 * rub * t.height), "#85796a", dirt * 0.6)
material(relief=0.05, tile_size=0.25, base=surface(albedo=mix(col, "#9c9284", on), roughness=0.78 + 0.08 * dirt, height=0.92 * t.height - 0.5 * t.sipe * t.height + 0.03 * r + 0.02 * rub + 0.22 * on * st.height))
