# Sugar cubes, 12 cm across: white and brown pressed lumps packed side by side, crystal grain, crumbled corners
crumbled = 0.4     # broken corners
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t")
def lumps(x, y):
    q = 545
    ys = y * 6
    j = floor(ys)
    xs = x * 6
    i = floor(xs)
    u, v = i % 6, j % 6
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    e = 0.465 - max(abs(a + 0.03 * (rnd(u, v, q + 1) - 0.5)), abs(b + 0.03 * (rnd(u, v, q + 2) - 0.5))) + 0.03 * noise(x, y, 0.012, 0.012, q)
    cx, cy = (rnd(u, v, q + 5) > 0.5) - 0.5, (rnd(u, v, q + 6) > 0.5) - 0.5
    e -= max(0, 0.05 + 0.2 * crumbled * rnd(u, v, q + 7) - hypot(a - cx, b - cy)) * 1.3
    if e > 0:
        h = 0.45 + 0.35 * rnd(u, v, q + 3) + 0.12 * smoothstep(e, 0, 0.05) + 0.12 * (rnd(u, v, q + 8) - 0.5) * a
    return h, (1 + u + 6 * v) * (h > 0), a, b, t
p    = lumps()
r    = tile_random(p.id, seed=552).value
w    = worley(scale=150, bend=0.3, seed=561)
gl   = tile_random(w.id, seed=569).value
cry  = 0.5 * w.border.smoothstep(0, 0.35) + 0.5 * gl
white = mix("#d8d5cf", "#f0eeea", cry)
brown = mix("#8f5c2a", "#c99556", cry)
on   = p.height.smoothstep(0.02, 0.35)
material(relief=0.02, tile_size=0.12, base=surface(albedo=(mix("#6a5a4b", mix(white, brown, (r - 0.68).smoothstep(0, 0.01)), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=580).value),
    roughness=0.72 - 0.45 * (gl - 0.75).smoothstep(0, 0.1), height=(p.height + 0.09 * cry * on) * (0.4 + 1.2 * depth)))
