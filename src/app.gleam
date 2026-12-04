//// Animator -- an application for program-generated drawings.

import builtins
import data.{type Library}
import drawing
import editor
import errors
import gleam/float
import gleam/int
import gleam/list
import gleam/result
import gleam/string
import lustre
import lustre/attribute as attr
import lustre/effect.{type Effect}
import lustre/element.{type Element}
import lustre/element/html
import lustre/event
import parser
import render
import shape.{type Path}

/// Your app's public address, once you've deployed it in Problem 13, such as
/// "https://your-username.github.io/animator/".
pub const public_url = "https://maxygtchen.github.io/animator/"

/// Set to True if you would like your app's URL included in the course gallery.
pub const include_app_in_gallery = False

/// A link to your video from Problem 14, which anyone with the link can watch.
pub const video_url = ""

/// Set to True if you would like your video included in the course gallery.
pub const include_video_in_gallery = False

// ── Model ──────────────────────────────────────────────────────────────────────

pub type Model {
  Model(
    // The code in the editor.
    source: String,
    // Whether the code editor is shown.
    code_open: Bool,
    output: String,
    shape_slider: Int,
    speed: Float,
    playing: Bool,
    library: Library,
    code_epoch: Int,
    epoch_drawing: String,
    epoch_owners: List(#(Int, String)),
  )
}

pub type Msg {
  SetCode(Int, String)
  SetShapeSlider(String)
  SetSpeedSlider(String)
  SelectDrawing(String)
  CreatedDrawing(String)
  TogglePlay
  ResetAnimation

  // Layout controls
  ToggleCode
}

// ── Init ───────────────────────────────────────────────────────────────────────

pub fn init(_flags: Nil) -> #(Model, Effect(Msg)) {
  let library = data.load()
  let source = data.current_source(library)
  #(
    Model(
      source: source,
      code_open: True,
      output: "",
      shape_slider: 10,
      speed: 1.0,
      playing: True,
      library: library,
      code_epoch: 0,
      epoch_drawing: library.current,
      epoch_owners: [],
    ),
    open_source(0, source),
  )
}

// Parse and evaluate a draw function at the given shape-slider value, returning
// the rendered paths on success, or a human-readable message on failure.
fn run_source(shape_slider: Int, source: String) -> Result(List(Path), String) {
  case parser.parse_program(source, builtins.global_frame()) {
    Error(msg) -> Error(msg)
    Ok(program) ->
      drawing.try_draw(shape_slider, program)
      // Convert Error(EvalError) to Error(String) with a useful error message.
      |> result.map_error(errors.error_message)
  }
}

fn path_color(index: Int) -> String {
  let assert Ok(bucket) = int.modulo(index, 8)
  case bucket {
    0 -> "#ff6b6b"
    1 -> "#feca57"
    2 -> "#48dbfb"
    3 -> "#ff9ff3"
    4 -> "#54a0ff"
    5 -> "#5f27cd"
    6 -> "#01a3a4"
    _ -> "#f368e0"
  }
}

fn to_render_paths(paths: List(Path)) -> List(render.RenderPath) {
  list.index_fold(paths, [], fn(acc, path, index) {
    [render.render_path(path, path_color(index)), ..acc]
  })
  |> list.reverse
}

fn speed_on_canvas(model: Model) -> Float {
  case model.playing {
    True -> model.speed
    False -> 0.0
  }
}

fn speed_slider_value(speed: Float) -> String {
  speed *. 100.0 |> float.round |> int.to_string
}

fn parse_slider_int(text: String) -> Result(Int, Nil) {
  case int.parse(string.trim(text)) {
    Ok(n) -> Ok(n)
    Error(Nil) -> Error(Nil)
  }
}

fn push_drawing(
  paths: List(Path),
  speed: Float,
  restart_clock: Bool,
) -> Effect(Msg) {
  effect.from(fn(_) {
    case restart_clock {
      True -> render.reset_clock()
      False -> Nil
    }
    render.set_drawing(to_render_paths(paths))
    render.set_speed(speed)
  })
}

fn apply_canvas_speed(speed: Float) -> Effect(Msg) {
  effect.from(fn(_) { render.set_speed(speed) })
}

fn clear_canvas() -> Effect(Msg) {
  effect.from(fn(_) {
    render.reset_clock()
    render.set_drawing([])
    render.set_speed(0.0)
  })
}

fn open_source(epoch: Int, source: String) -> Effect(Msg) {
  effect.batch([
    editor.mount(source, fn(text) { SetCode(epoch, text) }),
    effect.from(fn(dispatch) { dispatch(SetCode(epoch, source)) }),
  ])
}

fn flush_editor_source(model: Model) -> String {
  let live = editor.get_text()
  case live, model.source {
    "", src -> src
    text, _ -> text
  }
}

fn library_with_flushed_source(model: Model) -> Library {
  data.update_current_source(model.library, flush_editor_source(model))
}

fn remember_epoch(model: Model) -> List(#(Int, String)) {
  let owners = [#(model.code_epoch, model.epoch_drawing), ..model.epoch_owners]
  list.take(owners, 32)
}

fn begin_open_drawing(model: Model, library: Library, source: String) -> #(
  Model,
  Effect(Msg),
) {
  let epoch = model.code_epoch + 1
  #(
    Model(
      ..model,
      library: library,
      source: source,
      code_epoch: epoch,
      epoch_drawing: library.current,
      epoch_owners: remember_epoch(model),
      output: "",
    ),
    open_source(epoch, source),
  )
}

fn persist_late_edit(model: Model, epoch: Int, text: String) -> Model {
  case list.find(model.epoch_owners, fn(owner) {
    case owner {
      #(e, _) -> e == epoch
    }
  }) {
    Error(Nil) -> model
    Ok(#(_, name)) -> {
      let library =
        data.replace_drawing_source(model.library, name, text)
      data.save(library)
      Model(..model, library: library)
    }
  }
}

fn library_after_edit(model: Model, source: String) -> Library {
  let library = data.update_current_source(model.library, source)
  data.save(library)
  library
}

fn apply_source(model: Model, text: String) -> #(Model, Effect(Msg)) {
  let library = library_after_edit(model, text)
  let next =
    Model(..model, source: text, library: library, speed: 1.0, playing: True)
  case run_source(next.shape_slider, text) {
    Ok(paths) -> #(
      Model(..next, output: ""),
      push_drawing(paths, 1.0, True),
    )
    Error(msg) -> #(
      Model(..next, output: msg, playing: False),
      clear_canvas(),
    )
  }
}

fn begin_switch_drawing(model: Model, name: String) -> #(Model, Effect(Msg)) {
  let library = library_with_flushed_source(model)
  case data.source_for(library, name) {
    Error(Nil) -> #(model, effect.none())
    Ok(source) -> {
      let library = data.set_current(library, name)
      data.save(library)
      begin_open_drawing(model, library, source)
    }
  }
}

fn refresh_paths(model: Model, restart_clock: Bool) -> #(
  Model,
  Effect(Msg),
) {
  case run_source(model.shape_slider, model.source) {
    Ok(paths) -> #(
      Model(..model, output: ""),
      push_drawing(paths, speed_on_canvas(model), restart_clock),
    )
    Error(msg) -> #(Model(..model, output: msg), effect.none())
  }
}

// ── Update ─────────────────────────────────────────────────────────────────────

pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    ToggleCode -> #(Model(..model, code_open: !model.code_open), effect.none())

    // After each keystroke in the editor, evaluate user code and report errors.
    SetCode(epoch, text) ->
      case epoch == model.code_epoch {
        True -> apply_source(model, text)
        False -> #(persist_late_edit(model, epoch, text), effect.none())
      }

    SelectDrawing(name) ->
      case name == model.library.current {
        True -> #(model, effect.none())
        False ->
          case name == data.new_drawing_option {
            True ->
              #(
                model,
                effect.from(fn(dispatch) {
                  let library = library_with_flushed_source(model)
                  data.save(library)
                  let drawing_name = data.prompt_drawing_name()
                  case string.trim(drawing_name) {
                    "" -> Nil
                    trimmed -> dispatch(CreatedDrawing(trimmed))
                  }
                }),
              )
            False -> begin_switch_drawing(model, name)
          }
      }

    CreatedDrawing(name) -> {
      let library =
        library_with_flushed_source(model)
        |> data.upsert_drawing(name, data.blank_drawing)
      data.save(library)
      begin_open_drawing(
        Model(..model, speed: 1.0, playing: True),
        library,
        data.blank_drawing,
      )
    }

    SetShapeSlider(text) ->
      case parse_slider_int(text) {
        Error(Nil) -> #(model, effect.none())
        Ok(shape_slider) -> {
          let next = Model(..model, shape_slider: shape_slider)
          refresh_paths(next, True)
        }
      }

    SetSpeedSlider(text) ->
      case parse_slider_int(text) {
        Error(Nil) -> #(model, effect.none())
        Ok(slider) -> {
          let speed = int.to_float(slider) /. 100.0
          let next = Model(..model, speed: speed)
          #(
            next,
            case next.playing {
              True -> apply_canvas_speed(speed)
              False -> effect.none()
            },
          )
        }
      }

    TogglePlay -> {
      let playing = !model.playing
      let next = Model(..model, playing: playing)
      #(
        next,
        apply_canvas_speed(case playing {
          True -> next.speed
          False -> 0.0
        }),
      )
    }

    ResetAnimation -> #(
      model,
      effect.from(fn(_) {
        render.reset_clock()
        render.set_speed(speed_on_canvas(model))
      }),
    )
  }
}

// ── View ──────────────────────────────────────────────────────────────────
//
// Two side-by-side panes: the code editor on the left and its rendered output on
// the right. The code column can be hidden to expand the right pane.

pub fn view(model: Model) -> Element(Msg) {
  let app_class = case model.code_open {
    True -> "app"
    False -> "app code-hidden"
  }
  // The code column still exists even when hidden (CSS collapses it) so the
  // mounted CodeMirror editor keeps its state across show/hide.
  html.div([attr.class(app_class)], [
    html.div([attr.class("code-col")], [
      view_drawing_select(model),
      editor.view_panel(ToggleCode),
    ]),
    view_anim(model),
  ])
}

fn view_drawing_select(model: Model) -> Element(Msg) {
  let current = model.library.current
  let drawing_options =
    list.map(model.library.drawings, fn(drawing) {
      case drawing {
        data.Drawing(name, _) ->
          html.option(
            [
              attr.value(name),
              attr.selected(name == current),
            ],
            name,
          )
      }
    })
  html.div([attr.class("drawing-select-wrap")], [
    html.select(
      [
        attr.class("drawing-select"),
        attr.attribute("data-test-id", "drawing-select"),
        attr.value(current),
        event.on_change(SelectDrawing),
      ],
      list.append(
        drawing_options,
        [
          html.option([attr.value(data.new_drawing_option)], "+ New drawing"),
        ],
      ),
    ),
  ])
}

fn view_anim(model: Model) -> Element(Msg) {
  html.div([attr.class("canvas-area")], [
    view_reveal_code(model),
    html.canvas([attr.id("animation-canvas"), attr.class("canvas")]),
    view_playback_controls(model),
    view_output(model),
  ])
}

fn view_playback_controls(model: Model) -> Element(Msg) {
  let play_label = case model.playing {
    True -> "⏸"
    False -> "▶"
  }
  let play_title = case model.playing {
    True -> "Pause"
    False -> "Play"
  }
  html.div([attr.class("playback-controls")], [
    html.label([attr.class("slider-label")], [
      html.text("shape"),
      html.input([
        attr.type_("range"),
        attr.min("0"),
        attr.max("100"),
        attr.step("1"),
        attr.value(int.to_string(model.shape_slider)),
        attr.attribute("data-test-id", "shape-slider"),
        event.on_input(SetShapeSlider),
      ]),
    ]),
    html.label([attr.class("slider-label")], [
      html.text("speed"),
      html.input([
        attr.type_("range"),
        attr.min("-200"),
        attr.max("200"),
        attr.step("1"),
        attr.value(speed_slider_value(model.speed)),
        attr.attribute("data-test-id", "speed-slider"),
        event.on_input(SetSpeedSlider),
      ]),
    ]),
    html.button(
      [
        attr.class("icon-btn"),
        attr.attribute("title", play_title),
        event.on_click(TogglePlay),
      ],
      [html.text(play_label)],
    ),
    html.button(
      [
        attr.class("icon-btn"),
        attr.attribute("title", "Reset animation"),
        event.on_click(ResetAnimation),
      ],
      [html.text("↺")],
    ),
  ])
}

fn view_output(model: Model) -> Element(Msg) {
  case model.output {
    "" -> element.none()
    msg -> html.pre([attr.class("output")], [html.text(msg)])
  }
}

// The button that brings the code column back, overlaid on the top-left of the
// right pane. Nothing is rendered while the column is already showing (its own
// header holds the button that hides it).
fn view_reveal_code(model: Model) -> Element(Msg) {
  case model.code_open {
    True -> element.none()
    False ->
      html.button(
        [
          attr.class("icon-btn reveal-code"),
          attr.attribute("title", "Show code"),
          event.on_click(ToggleCode),
        ],
        [html.text("⟩")],
      )
  }
}

// ── Main ───────────────────────────────────────────────────────────────────────

pub fn main() -> Nil {
  let app = lustre.application(init, update, view)
  let assert Ok(_) = lustre.start(app, "#app", Nil)
  Nil
}
