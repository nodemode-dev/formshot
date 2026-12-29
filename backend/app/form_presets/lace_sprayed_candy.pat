# Lace-sprayed candy paint, 40 cm across: custom panel sprayed through lace, purple net and flowers over silver base, candy fade and deep clear
fade = 0.5         # depth of the candy colour
@pixel(units=5, out="lace")
def form(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    r, t = hypot(a, b), atan2(b, a) / 6.2832
    s = (i + j) % 2
    u, v = (x + y) * 6, (x - y) * 6
    net = max(abs(fract(u) - 0.5), abs(fract(v) - 0.5))
    z = smoothstep(net, 0.37, 0.43)
    p = abs(fract(t * 6 + 0.5 * s) - 0.5) * 2
    R = 0.3 + 0.14 * sqrt(1 - p * p)
    if r < R:
        z = smoothstep(R - r, 0.03, 0.022) 
        inner = 0.2 + 0.1 * (1 - p)
        z = max(z, smoothstep(abs(r - inner), 0.02, 0.012))
        z = max(z, smoothstep(p, 0.88, 0.95) * (r > 0.1))
        z = max(z, smoothstep(r, 0.09, 0.08) - smoothstep(r, 0.05, 0.04))
        if r > inner and z < 0.5:
            z = max(z, smoothstep(abs(fract(r * 26) - 0.5), 0.3, 0.38) * 0.9)
    return z
m    = form()
rag  = fbm(freq=60, octaves=4, gain=0.8, seed=272)
lace = (m.lace.blur(0.0012) + 0.35 * (rag - 0.5)).smoothstep(0.35, 0.7)
f    = worley(scale=190, seed=279)
fl   = tile_random(f.id, seed=286).value
wash = fbm(freq=2, octaves=4, gain=0.5, seed=293).auto_levels()
candy = mix("#8a4fc0", "#4d63d8", wash)
silver = mix("#b9bccb", "#eceaf0", fl)
base_ = mix(silver, candy, 0.35 + 0.5 * fade)
material(relief=0.0006, tile_size=0.4, base=surface(albedo=mix(mix(base_, silver, 0.25 * fl), mix("#3b1a66", "#2a2f7c", wash), lace * 0.9), metallic=0, roughness=0.05 + 0.07 * fl, height=0.5 + 0.15 * fbm(freq=30, octaves=2, gain=0.4, seed=300)))
