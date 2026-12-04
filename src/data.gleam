//// The library of saved drawings. A drawing is a name and the source of its draw
//// function.

import examples
import gleam/dynamic/decode
import gleam/json
import gleam/list
import gleam/result
import gleam/string

// ── localStorage (data_ffi.mjs) ───────────────────────────────────────────────

/// The string stored in localStorage under key, or an Error if there isn't one.
@external(javascript, "./data_ffi.mjs", "storageGet")
pub fn storage_get(key: String) -> Result(String, Nil)

/// Store value in localStorage under key, replacing anything already there. If that
/// isn't possible, this logs the reason to the browser console.
@external(javascript, "./data_ffi.mjs", "storageSet")
pub fn storage_set(key: String, value: String) -> Nil

// ── The new-drawing prompt (data_ffi.mjs) ─────────────────────────────────────

/// Prompt the user to name a new drawing; "" (empty string) means they
/// cancelled or left it blank.
@external(javascript, "./data_ffi.mjs", "promptDrawingName")
pub fn prompt_drawing_name() -> String

// ── Library ───────────────────────────────────────────────────────────────────

pub type Drawing {
  Drawing(name: String, source: String)
}

pub type Library {
  Library(current: String, drawings: List(Drawing))
}

pub const new_drawing_option = "__new__"

pub const blank_drawing = "fn draw(shape_slider: Int) -> List(Path) {
  let len = 100 + shape_slider * 8
  [
    Path(Line(Point(0 - len, 0), Point(len, 0)), 0, 12, 3),
    Path(Line(Point(0, 0 - len), Point(0, len)), 4, 16, 3),
    Path(Line(Point(0, 0), Point(len, len)), 8, 20, 3),
  ]
}
"

const storage_key = "animator-library"

/// Load the saved library, or the built-in examples when nothing is stored.
pub fn load() -> Library {
  case storage_get(storage_key) {
    Error(Nil) -> library_from_examples()
    Ok(raw) ->
      case decode_library(raw) {
        Ok(library) ->
          library |> migrate_examples |> merge_example_drawings
        Error(Nil) -> library_from_examples()
      }
  }
}

/// Persist the library as JSON (source code is stored as plain text in the value).
pub fn save(library: Library) -> Nil {
  storage_set(storage_key, encode_library(library))
}

pub fn current_source(library: Library) -> String {
  case source_for(library, library.current) {
    Ok(source) -> source
    Error(Nil) -> blank_drawing
  }
}

pub fn source_for(library: Library, name: String) -> Result(String, Nil) {
  list.find_map(library.drawings, fn(drawing) {
    case drawing {
      Drawing(n, source) if n == name -> Ok(source)
      _ -> Error(Nil)
    }
  })
}

pub fn set_current(library: Library, name: String) -> Library {
  Library(..library, current: name)
}

pub fn update_current_source(library: Library, source: String) -> Library {
  replace_drawing_source(library, library.current, source)
}

pub fn replace_drawing_source(
  library: Library,
  name: String,
  source: String,
) -> Library {
  let drawings =
    list.map(library.drawings, fn(drawing) {
      case drawing {
        Drawing(n, _) if n == name -> Drawing(n, source)
        other -> other
      }
    })
  Library(..library, drawings: drawings)
}

pub fn upsert_drawing(library: Library, name: String, source: String) -> Library {
  let without =
    list.filter(library.drawings, fn(d) {
      case d {
        Drawing(n, _) -> n != name
      }
    })
  Library(
    current: name,
    drawings: list.append(without, [Drawing(name, source)]),
  )
}

/// Built-in example drawings saved before they used shape_slider get refreshed
/// from src/examples.gleam (only when they still match the old template).
fn migrate_examples(library: Library) -> Library {
  let drawings =
    list.map(library.drawings, fn(drawing) {
      case drawing {
        Drawing("fan", source) ->
          case string.contains(source, "fan(30, Point(-200, -200))") {
            True -> refresh_named_example("fan", drawing)
            False -> drawing
          }
        Drawing("kaleidoscope", source) ->
          case string.contains(source, "case p {") {
            True -> refresh_named_example("kaleidoscope", drawing)
            False -> drawing
          }
        Drawing("dragon_curve", source) ->
          case string.contains(source, "case n {") {
            True -> refresh_named_example("dragon_curve", drawing)
            False -> drawing
          }
        _ -> drawing
      }
    })
  Library(..library, drawings: drawings)
}

fn refresh_named_example(name: String, drawing: Drawing) -> Drawing {
  case example_source(name) {
    Ok(fresh) -> Drawing(name, fresh)
    Error(Nil) -> drawing
  }
}

fn example_source(name: String) -> Result(String, Nil) {
  list.find_map(examples.all, fn(entry) {
    case entry {
      #(n, source) if n == name -> Ok(source)
      _ -> Error(Nil)
    }
  })
}

fn merge_example_drawings(library: Library) -> Library {
  list.fold(examples.all, library, fn(lib, entry) {
    let #(name, source) = entry
    case source_for(lib, name) {
      Ok(_) -> lib
      Error(Nil) ->
        Library(..lib, drawings: list.append(lib.drawings, [Drawing(name, source)]))
    }
  })
}

fn library_from_examples() -> Library {
  let drawings =
    list.map(examples.all, fn(entry) {
      let #(name, source) = entry
      Drawing(name, source)
    })
  case list.first(drawings) {
    Error(Nil) -> Library(current: "", drawings: [])
    Ok(Drawing(name, _)) -> Library(current: name, drawings: drawings)
  }
}

fn encode_library(library: Library) -> String {
  json.to_string(json.object([
    #("current", json.string(library.current)),
    #(
      "drawings",
      json.array(library.drawings, fn(drawing) {
        case drawing {
          Drawing(name, source) ->
            json.object([
              #("name", json.string(name)),
              #("source", json.string(source)),
            ])
        }
      }),
    ),
  ]))
}

fn drawing_decoder() -> decode.Decoder(Drawing) {
  use name <- decode.field("name", decode.string)
  use source <- decode.field("source", decode.string)
  decode.success(Drawing(name, source))
}

fn library_decoder() -> decode.Decoder(Library) {
  use current <- decode.field("current", decode.string)
  use drawings <- decode.field("drawings", decode.list(drawing_decoder()))
  decode.success(Library(current:, drawings:))
}

fn decode_library(raw: String) -> Result(Library, Nil) {
  json.parse(raw, library_decoder())
  |> result.map_error(fn(_) { Nil })
}