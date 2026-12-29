# Three-strand hemp rope, 20 cm across: thick laid ropes lying side by side, twisted strands and hairy tarred hemp, ship rigging
fluffy = 0.4       # loose fibres
@helper
def laid(d, t, lay):
    w = asin(clamp(d, -1, 1)) / 1.5708
    s = t + lay * 0.75 * w
    n = floor(s)
    f = s - n - 0.5
    z = sqrt(max(1 - d * d, 0)) * (0.66 + 0.34 * sqrt(max(1 - (f / 0.52) ** 2, 0)))
    return z, n, sin(6.2832 * (2.5 * f - 1.7 * lay * w + 0.6 * t))
@pixel(units=5, out="height id ply")
def ropes(x, y):
    w = x + 0.05 * sin(6.2832 * y / 5) + 0.03 * noise(x, y, 2, 2.5, 1101)
    i = floor(w)
    d = (w - i - 0.5) / 0.51
    z, n, p = laid(d, y * 2.4 + 0.4 * (i % 5), 1)
    return z, 1 + (i % 5) + 5 * (n % 3), p
k    = ropes()
r    = tile_random(k.id, seed=1102).value
fuzz = fbm(freq=140, octaves=5, gain=1.0, seed=1103)
hair = scratches(count=1500, length=(0.01, 0.05), width=0.0009, angle_spread=180, curve=0.9, seed=1104)
on   = k.height.smoothstep(0.03, 0.14)
tone = mix("#6f5535", "#cfae78", (0.35 * r + 0.3 * fuzz + 0.18 * k.ply + 0.3 * k.height).clamp())
rope = mix(tone * (0.45 + 0.55 * k.height.smoothstep(0.05, 0.7) + 0.08 * k.ply), "#cfae78", hair * fluffy * 0.5)
material(relief=0.036, tile_size=0.2, base=surface(albedo=mix("#2a2622", rope, on), roughness=0.88 + 0.06 * fuzz, height=k.height + (0.035 * k.ply + 0.035 * fuzz + 0.02 * hair) * on))
