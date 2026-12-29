# Steel wire rope, 12 cm across: thick hoisting ropes side by side, six strands laid round and every strand spun of wires, black grease in the lay
grease = 0.5       # grease in the lay
@pixel(units=3, out="height id wid")
def form(x, y):
    x, y = (x + 0.35) % 3, y
    i = floor(x)
    u = (x - i - 0.5) * 2.04
    if abs(u) >= 1:
        return 0, 0, 0
    a = asin(u) / 6.2832
    s = 1 - 2 * (i % 2)
    p = (a * 6 * s + y + rnd(i, 1, 621)) 
    k = floor(p)
    f = (p - k - 0.5) * 2
    st = sqrt(max(1 - f * f, 0))
    b = asin(clamp(f, -1, 1)) / 6.2832
    w = b * 14 - y * 2 * s * s - a * 4 * s
    n = floor(w)
    g = (w - n - 0.5) * 2
    z = sqrt(1 - u * u) * (0.72 + 0.28 * st) + 0.07 * sqrt(max(1 - g * g, 0)) * st
    return z, 1 + k % 3 + 6 * i, 1 + (n + 60) % 6 + 40 * (k % 3) + 200 * i
m    = form()
r, q = tile_random(m.wid, seed=628).value, tile_random(m.id, seed=635).value
low  = 1 - cavity(m.height, radius=0.012, strength=6)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=642)
blk  = (low * 0.9 + 0.5 * soft - 0.75 + 0.45 * grease).smoothstep(0, 0.25)
on   = 1 - max(blk, 1 - m.height.smoothstep(0, 0.1)).threshold(0.55)
fine = fbm(freq=90, octaves=3, gain=0.85, seed=649)
material(relief=0.17, tile_size=0.12, base=surface(albedo=mix(mix("#23211f", "#3a3733", soft), mix("#989b9d", "#d8dadb", 0.6 * r + 0.2 * fine + 0.2 * q), on), metallic=on, roughness=mix(0.4, 0.26 + 0.14 * fine + 0.1 * r, on), height=m.height))
