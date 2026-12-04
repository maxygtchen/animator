//// The drawings that a browser with no saved library starts with: each one's
//// name and source.

pub const all = [
  #(
    "fan",
    "fn draw(shape_slider: Int) -> List(Path) {
  let n = 15 + shape_slider / 2
  fan(n, Point(-200, -200))
}

fn fan(n: Int, start: Point) -> List(Path) {
  case n > 0 {
    True -> [Path(Line(start, Point(n * 10, 200)), 0, 30, 3), ..fan(n - 1, start)]
    False -> []
  }
}
",
  ),
  #(
    "square_spiral",
    "fn draw(shape_slider: Int) -> List(Path) {
  let turns = 20 + shape_slider / 4
  spiral(Point(0, 0), Point(1, 0), 0, turns)
}

fn spiral(p: Point, d: Point, i: Int, n: Int) -> List(Path) {
  case i == n {
    True -> []
    False -> {
      let len = { i / 2 + 1 } * 24
      let q = Point(p.x + d.x * len, p.y + d.y * len)
      [
        Path(Line(p, q), i * 3, i * 3 + 3, 3),
        ..spiral(q, Point(0 - d.y, d.x), i + 1, n)
      ]
    }
  }
}
",
  ),
  #(
    "string_art",
    "fn draw(shape_slider: Int) -> List(Path) {
  let n = 8 + shape_slider / 10
  list.flatten([
    quadrant(1, 1, n, 0),
    quadrant(-1, 1, n, n + 1),
    quadrant(-1, -1, n, { n + 1 } * 2),
    quadrant(1, -1, n, { n + 1 } * 3),
  ])
}

fn quadrant(sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {
  strings(0, sx, sy, n, base)
}

fn strings(i: Int, sx: Int, sy: Int, n: Int, base: Int) -> List(Path) {
  case i > n {
    True -> []
    False -> {
      let a = Point(sx * 420 * i / n, 0)
      let b = Point(0, sy * 420 * { n - i } / n)
      let t = { base + i } * 2
      [Path(Line(a, b), t, t + 8, 2), ..strings(i + 1, sx, sy, n, base)]
    }
  }
}
",
  ),
  #(
    "tree",
    "fn draw(shape_slider: Int) -> List(Path) {
  let depth = 4 + shape_slider / 20
  branch(Point(0, 420), Point(0, -220), 0, depth)
}

fn branch(p: Point, d: Point, level: Int, depth: Int) -> List(Path) {
  case level == depth {
    True -> []
    False -> {
      let q = Point(p.x + d.x, p.y + d.y)
      let left = Point({ d.x - d.y } / 2, { d.y + d.x } / 2)
      let right = Point({ d.x + d.y } / 2, { d.y - d.x } / 2)
      [
        Path(Line(p, q), level * 4, level * 4 + 4, depth - level),
        ..list.append(
          branch(q, left, level + 1, depth),
          branch(q, right, level + 1, depth),
        )
      ]
    }
  }
}
",
  ),
  #(
    "fireworks",
    "fn draw(shape_slider: Int) -> List(Path) {
  let bursts = 2 + shape_slider / 5
  fireworks(0, bursts)
}

fn fireworks(i: Int, n: Int) -> List(Path) {
  case i >= n {
    True -> []
    False -> {
      let cx = random(-320, 320)
      let cy = random(-220, 220)
      let radius = random(70, 160)
      let start = i * 10
      let end = start + 5
      list.append(
        burst(Point(cx, cy), radius, start, end),
        fireworks(i + 1, n),
      )
    }
  }
}

fn burst(center: Point, radius: Int, start: Int, end: Int) -> List(Path) {
  list.flatten([
    fire_ray(center, radius, 1, 0, start, end),
    fire_ray(center, radius, 1, 1, start, end),
    fire_ray(center, radius, 0, 1, start, end),
    fire_ray(center, radius, -1, 1, start, end),
    fire_ray(center, radius, -1, 0, start, end),
    fire_ray(center, radius, -1, -1, start, end),
    fire_ray(center, radius, 0, -1, start, end),
    fire_ray(center, radius, 1, -1, start, end),
  ])
}

fn fire_ray(
  c: Point,
  r: Int,
  dx: Int,
  dy: Int,
  start: Int,
  end: Int,
) -> List(Path) {
  let q = case dx == 0 || dy == 0 {
    True -> Point(c.x + dx * r, c.y + dy * r)
    False -> Point(c.x + dx * r * 7 / 10, c.y + dy * r * 7 / 10)
  }
  [Path(Line(c, q), start, end, 2)]
}
",
  ),
  #(
    "dragon_curve",
    "fn draw(shape_slider: Int) -> List(Path) {
  let levels = 3 + shape_slider / 12
  dragon(levels, Point(-220, 0), Point(220, 0), 0)
}

fn dragon(n: Int, a: Point, b: Point, t: Int) -> List(Path) {
  case n == 0 {
    True -> [Path(Line(a, b), t, t + 2, 2)]
    False -> {
      let mx = { a.x + b.x } / 2 + { b.y - a.y } / 2
      let my = { a.y + b.y } / 2 - { b.x - a.x } / 2
      let m = Point(mx, my)
      let first = dragon(n - 1, a, m, t)
      let t2 = t + list.length(first) * 2
      list.append(first, dragon(n - 1, m, b, t2))
    }
  }
}
",
  ),
  #(
    "kaleidoscope",
    "fn draw(shape_slider: Int) -> List(Path) {
  let depth = 2 + shape_slider / 10
  let seed = motif(Point(40, 20), Point(0, 55), 0, depth, 0)
  list.flatten([
    seed,
    list.map(seed, flip_x),
    list.map(seed, flip_y),
    list.map(seed, flip_xy),
  ])
}

fn motif(p: Point, d: Point, level: Int, max: Int, t: Int) -> List(Path) {
  case level >= max {
    True -> []
    False -> {
      let q = Point(p.x + d.x, p.y + d.y)
      let left = Point({ d.x - d.y } / 2, { d.y + d.x } / 2)
      let right = Point({ d.x + d.y } / 2, { d.y - d.x } / 2)
      [
        Path(Line(p, q), t, t + 2, 2),
        ..list.append(
          motif(q, left, level + 1, max, t + 2),
          motif(q, right, level + 1, max, t + 2),
        )
      ]
    }
  }
}

fn flip_x(p: Path) -> Path {
  let a = p.shape.start
  let b = p.shape.end
  Path(
    Line(Point(0 - a.x, a.y), Point(0 - b.x, b.y)),
    p.start,
    p.end,
    p.thickness,
  )
}

fn flip_y(p: Path) -> Path {
  let a = p.shape.start
  let b = p.shape.end
  Path(
    Line(Point(a.x, 0 - a.y), Point(b.x, 0 - b.y)),
    p.start,
    p.end,
    p.thickness,
  )
}

fn flip_xy(p: Path) -> Path {
  let a = p.shape.start
  let b = p.shape.end
  Path(
    Line(Point(0 - a.x, 0 - a.y), Point(0 - b.x, 0 - b.y)),
    p.start,
    p.end,
    p.thickness,
  )
}
",
  ),
]
