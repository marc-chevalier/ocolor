type Format.stag += Ocolor_styles_tag of Ocolor_types.style list
type Format.stag += Ocolor_style_tag of Ocolor_types.style
type Format.stag += Ocolor_link_tag of string option * string


type seq = {
  sgr: Ocolor_sgr.sgr_seq option;
  osc: Ocolor_osc.osc_seq option;
}

type reset_what = {
  link: bool;
  style: bool;
}

(* What to do to enable or disable the style. *)
type action =
  | Do of seq (* Apply the sequence. That's all. *)
  | NothingToDo (* The new style is already enabled, so do nothing. *)
  | ResetAndApply of reset_what

module type STACK =
  (sig
    type elem
    type t

    val init: t
    val push: elem -> t -> t * action
    val pop: t -> t * action (* Pop and yields the previous style, so, the new top of the stack. We don't care about the previous top! *)
    val current_command: t -> Ocolor_types.command option

    val analyze: string -> elem option
    val analyze_command: Ocolor_types.command -> elem option
  end)

module type SGR_STACK_PARAMETERS =
  (sig
    type elem
    val reset: Ocolor_sgr.sgr_seq
    val seq_of_elem: elem -> Ocolor_sgr.sgr_seq
    val style_of_elem: elem -> Ocolor_types.style
    val analyze: string -> elem option
    val analyze_style: Ocolor_types.style -> elem option
  end)

(* Signal when poping from an empty stack. Should never be raised since
   {!Format} ignore closing tags when there are none open. Thus, each pop
   (closing tag) should happen after a push (the corresponding opening tag).
*)
exception AbsurdPop

module MakeSgrStack(P: SGR_STACK_PARAMETERS) : STACK =
  (struct
    type elem = P.elem
    type t = elem list

    let init : t = []

    let push (c: elem) (t: t) : t * action =
      match t with
      | hd::_ when c = hd -> c::t, NothingToDo
      | _ -> c::t, Do {sgr=Some (P.seq_of_elem c); osc=None}

    let pop (t: t) : t * action =
      match t with
      | o::t::q when o = t -> t::q, NothingToDo
      | _::t::q -> t::q, Do {sgr=Some (P.seq_of_elem t); osc=None}
      | [_] -> [], Do {sgr=Some P.reset; osc=None}
      | [] -> raise AbsurdPop

    let current_command (t: t) : Ocolor_types.command option =
      match t with
      | [] -> None
      | t::_ -> Some (Sgr (P.style_of_elem t))

    let analyze (s: string) : elem option = P.analyze s
    let analyze_command (command: Ocolor_types.command) : elem option =
      match command with
      | Sgr style -> P.analyze_style style
      | Osc _ -> None
  end)


module type SGR_COUNTER_PARAMETERS =
  (sig
    val reset: Ocolor_types.style option
    val style: Ocolor_types.style
    val kw: string list
  end)

module MakeSgrCounter(P: SGR_COUNTER_PARAMETERS) : STACK =
  (struct
    type elem = unit
    type t = int

    let init : t = 0

    let reset : seq option =
      match P.reset with
      | None -> None
      | Some reset -> Some {sgr=Some (Ocolor_sgr.seq_of_style reset); osc=None}

    let style : seq = {sgr=Some (Ocolor_sgr.seq_of_style P.style); osc=None}

    let push ((): elem) (t: t) : t * action =
      match t with
      | 0 -> 1, Do style
      | n -> n+1, NothingToDo

    let pop (t: t) : t * action =
      match t with
      | 0 -> raise AbsurdPop
      | 1 ->
        let action =
          match reset with
          | Some reset -> Do reset
          | None -> ResetAndApply {link=false; style=true}
        in
        0, action
      | n -> n - 1, NothingToDo

    let current_command (t: t) : Ocolor_types.command option =
      match t with
      | 0 -> None
      | _ -> Some (Sgr P.style)

    let analyze (s: string) : elem option =
      if List.mem s P.kw then
        Some ()
      else
        None

    let analyze_command (command: Ocolor_types.command) : elem option =
      match command with
      | Sgr style -> if style = P.style then Some () else None
      | Osc _ -> None
  end)

let x11_color_of_string (s: string) : Ocolor_types.color option =
  match Ocolor_x11.color_of_string s with
  | None -> None
  | Some (r24, g24, b24) -> Some Ocolor_types.(C24 {r24; g24; b24})

let css_color_of_string (s: string) : Ocolor_types.color option =
  match Ocolor_css.color_of_string s with
  | None -> None
  | Some (r24, g24, b24) -> Some Ocolor_types.(C24 {r24; g24; b24})

let xterm_color_of_string (s: string) : Ocolor_types.color option =
  match Ocolor_xterm.color_of_string s with
  | None -> None
  | Some (r24, g24, b24) -> Some Ocolor_types.(C24 {r24; g24; b24})

let xterm_color_of_id (id: int) : Ocolor_types.color option =
  match Ocolor_xterm.color_of_id id with
  | None -> None
  | Some (r24, g24, b24) -> Some Ocolor_types.(C24 {r24; g24; b24})

let analyze_fg (s: string) : Ocolor_types.color option =
  match s with
  | "black" -> Some Ocolor_types.(C4 black)
  | "red" -> Some Ocolor_types.(C4 red)
  | "green" -> Some Ocolor_types.(C4 green)
  | "blue" -> Some Ocolor_types.(C4 blue)
  | "yellow" -> Some Ocolor_types.(C4 yellow)
  | "magenta" -> Some Ocolor_types.(C4 magenta)
  | "cyan" -> Some Ocolor_types.(C4 cyan)
  | "white" -> Some Ocolor_types.(C4 white)
  | "hi_black" -> Some Ocolor_types.(C4 hi_black)
  | "hi_red" -> Some Ocolor_types.(C4 hi_red)
  | "hi_green" -> Some Ocolor_types.(C4 hi_green)
  | "hi_blue" -> Some Ocolor_types.(C4 hi_blue)
  | "hi_yellow" -> Some Ocolor_types.(C4 hi_yellow)
  | "hi_magenta" -> Some Ocolor_types.(C4 hi_magenta)
  | "hi_cyan" -> Some Ocolor_types.(C4 hi_cyan)
  | "hi_white" -> Some Ocolor_types.(C4 hi_white)
  | _ ->
    match x11_color_of_string s with
    | Some c -> Some c
    | None ->
      let parsers : (string -> Ocolor_types.color option) list = [
        (fun s -> Scanf.sscanf s "x11_%s" x11_color_of_string);
        (fun s -> Scanf.sscanf s "x11:%s" x11_color_of_string);
        (fun s -> Scanf.sscanf s "css_%s" css_color_of_string);
        (fun s -> Scanf.sscanf s "css:%s" css_color_of_string);
        (fun s -> Scanf.sscanf s "xterm_0x%x" xterm_color_of_id);
        (fun s -> Scanf.sscanf s "xterm:0x%x" xterm_color_of_id);
        (fun s -> Scanf.sscanf s "xterm_%d" xterm_color_of_id);
        (fun s -> Scanf.sscanf s "xterm:%d" xterm_color_of_id);
        (fun s -> Scanf.sscanf s "xterm_%s" xterm_color_of_string);
        (fun s -> Scanf.sscanf s "xterm:%s" xterm_color_of_string);
        (fun s -> Scanf.sscanf s "c6(%d, %d, %d)"
            (fun r6 g6 b6 ->
               if 0 <= r6 && r6 < 6 && 0 <= g6 && g6 < 6 && 0 <= b6 && b6 < 6
               then Some Ocolor_types.(C8 (Cube6 {r6;g6;b6}))
               else None
            )
        );
        (fun s -> Scanf.sscanf s "gs(%d)"
            (fun gs ->
               if 0 <= gs && gs < 24
               then Some Ocolor_types.(C8 (Grayscale gs))
               else None
            )
        );
        (fun s -> Scanf.sscanf s "rgb(%d, %d, %d)"
            (fun r24 g24 b24 ->
               if 0 <= r24 && r24 <= 0xff && 0 <= g24 && g24 <= 0xff && 0 <= b24 && b24 <= 0xff
               then Some Ocolor_types.(C24 {r24;g24;b24})
               else None
            )
        );
        (fun s -> Scanf.sscanf s "rgb(0x%x, 0x%x, 0x%x)"
            (fun r24 g24 b24 ->
               if 0 <= r24 && r24 <= 0xff && 0 <= g24 && g24 <= 0xff && 0 <= b24 && b24 <= 0xff
               then Some Ocolor_types.(C24 {r24;g24;b24})
               else None
            )
        );
        (fun s -> Scanf.sscanf s "#%2x%2x%2x"
            (fun r24 g24 b24 ->
               if 0 <= r24 && r24 <= 0xff && 0 <= g24 && g24 <= 0xff && 0 <= b24 && b24 <= 0xff
               then Some Ocolor_types.(C24 {r24;g24;b24})
               else None
            )
        );
        (fun s -> Scanf.sscanf s "#%1x%1x%1x"
            (fun r24 g24 b24 ->
               if 0 <= r24 && r24 < 0xf && 0 <= g24 && g24 <= 0xf && 0 <= b24 && b24 <= 0xf then
                 let r24 = r24 * 0x10 in
                 let g24 = g24 * 0x10 in
                 let b24 = b24 * 0x10 in
                 Some Ocolor_types.(C24 {r24;g24;b24})
               else None
            )
        );
      ]
      in
      let rec loop parsers =
        match parsers with
        | [] -> None
        | t::q ->
          try
            t s
          with Scanf.Scan_failure _ | End_of_file | Failure _ | Invalid_argument _ -> loop q
      in
      loop parsers

let analyze_style_fg (style: Ocolor_types.style) : Ocolor_types.color option =
  (match style with
   | Ocolor_types.Fg c -> Some c
   | _ -> None)
  [@warning "-4"]

let analyze_bg (s: string) : Ocolor_types.color option =
  try
    Scanf.sscanf s "bg_%s" (fun c -> analyze_fg c)
  with Scanf.Scan_failure _ | End_of_file | Failure _ | Invalid_argument _ ->
  try
    Scanf.sscanf s "bg:%s" (fun c -> analyze_fg c)
  with Scanf.Scan_failure _ | End_of_file | Failure _ | Invalid_argument _ -> None

let analyze_style_bg (style: Ocolor_types.style) : Ocolor_types.color option =
  (match style with
   | Ocolor_types.Bg c -> Some c
   | _ -> None)
  [@warning "-4"]

let analyze_underlined (s: string) : bool option =
  match s with
  | "ul"
  | "under"
  | "underlined" -> Some false
  | "uul" | "dul"
  | "uunder" | "dunderlined"
  | "doubleunderlined" -> Some true
  | _ -> None

let analyze_style_underlined (style: Ocolor_types.style) : bool option =
  (match style with
   | Ocolor_types.Underlined -> Some false
   | Ocolor_types.DoubleUnderlined -> Some true
   | _ -> None)
  [@warning "-4"]

let analyze_font (s: string) : int option =
  try
    Scanf.sscanf s "font(%d)" (fun i -> Some i)
  with Scanf.Scan_failure _ | End_of_file | Failure _ | Invalid_argument _ -> None

let analyze_style_font (style: Ocolor_types.style) : int option =
  (match style with
   | Ocolor_types.Font i -> Some i
   | _ -> None)
  [@warning "-4"]

module Fg_color_stack = MakeSgrStack(struct type elem = Ocolor_types.color let reset = Ocolor_sgr.default_fg_seq let seq_of_elem = Ocolor_sgr.fg_color_seq let analyze = analyze_fg let analyze_style = analyze_style_fg let style_of_elem c = Ocolor_types.Fg c end)
module Bg_color_stack = MakeSgrStack(struct type elem = Ocolor_types.color let reset = Ocolor_sgr.default_bg_seq let seq_of_elem = Ocolor_sgr.bg_color_seq let analyze = analyze_bg let analyze_style = analyze_style_bg let style_of_elem c = Ocolor_types.Bg c end)
module Font_stack = MakeSgrStack(struct type elem = int let reset = Ocolor_sgr.default_font_seq let seq_of_elem = Ocolor_sgr.font_seq let analyze = analyze_font let analyze_style = analyze_style_font let style_of_elem i = Ocolor_types.Font i end)
module Underlined_stack = MakeSgrStack(struct type elem = bool let reset = Ocolor_sgr.underlined_off_seq let seq_of_elem b = if b then Ocolor_sgr.double_underlined_seq else Ocolor_sgr.underlined_seq let analyze = analyze_underlined let analyze_style = analyze_style_underlined let style_of_elem b = if b then Ocolor_types.DoubleUnderlined else Ocolor_types.Underlined end)

module Bold_counter = MakeSgrCounter(struct let style = Ocolor_types.Bold let reset = None let kw = ["b"; "bold"] end)
module Faint_counter = MakeSgrCounter(struct let style = Ocolor_types.Faint let reset = None let kw = ["faint"] end)
module Blink_counter = MakeSgrCounter(struct let style = Ocolor_types.Blink let reset = Some Ocolor_types.Blink_off let kw = ["blink"] end)
module Conceal_counter = MakeSgrCounter(struct let style = Ocolor_types.Conceal let reset = Some Ocolor_types.Conceal_off let kw = ["conceal"] end)
module Fraktur_counter = MakeSgrCounter(struct let style = Ocolor_types.Fraktur let reset = None let kw = ["frak"; "fraktur"] end)
module Reverse_counter = MakeSgrCounter(struct let style = Ocolor_types.Reverse_video let reset = Some Ocolor_types.Reverse_video_off let kw = ["reverse"] end)
module Crossed_counter = MakeSgrCounter(struct let style = Ocolor_types.Crossed_out let reset = Some Ocolor_types.Crossed_out_off let kw = ["crossed"] end)
module Framed_counter = MakeSgrCounter(struct let style = Ocolor_types.Framed let reset = None let kw = ["framed"] end)
module Italic_counter = MakeSgrCounter(struct let style = Ocolor_types.Italic let reset = None let kw = ["italic"; "it"] end)
module Encircled_counter = MakeSgrCounter(struct let style = Ocolor_types.Encircled let reset = None let kw = ["encircled"] end)
module Overlined_counter = MakeSgrCounter(struct let style = Ocolor_types.Overlined let reset = Some Ocolor_types.Overlined_off let kw = ["ol"; "over"; "overlined"] end)

module Link_stack : STACK =
  (struct
    type elem = {
      id: string option;
      link: string;
    }
    type t = elem list

    let init : t = []

    let push (c: elem) (t: t) : t * action =
      match t with
      | hd::_ when c = hd -> c::t, NothingToDo
      | _ -> c::t, Do {sgr=None; osc=Some (Ocolor_osc.command_string_of_link c.id c.link);}

    let pop (t: t) : t * action =
      match t with
      | o::t::q when o = t -> t::q, NothingToDo
      | _::({id; link} as t)::q -> t::q, Do {sgr=None; osc=Some (Ocolor_osc.command_string_of_link id link)}
      | [_] -> [], Do {sgr=None; osc=Some Ocolor_osc.reset_link}
      | [] -> raise AbsurdPop

    let current_command (t: t) : Ocolor_types.command option =
      match t with
      | [] -> None
      | {id; link}::_ -> Some (Osc (Link (id, link)))

    let analyze (s: string) : elem option =
      try
        Scanf.sscanf s "link:%s" (fun link -> Some ({id=None; link}))
      with Scanf.Scan_failure _ | End_of_file | Failure _ | Invalid_argument _ -> None

    let analyze_command (command: Ocolor_types.command) : elem option =
      match command with
      | Sgr _ -> None
      | Osc (Link (id, link)) -> Some {id; link}
  end)

type handled_stack = Opaque_stack : (module STACK with type t = 'a) * 'a -> handled_stack

type formatter =
  {
    fmt: Format.formatter;
    mutable stacks: handled_stack list;
  }

let init_stacks : handled_stack list =
  [
    Opaque_stack((module Fg_color_stack), Fg_color_stack.init);
    Opaque_stack((module Bg_color_stack), Bg_color_stack.init);
    Opaque_stack((module Font_stack), Font_stack.init);
    Opaque_stack((module Underlined_stack), Underlined_stack.init);
    Opaque_stack((module Bold_counter), Bold_counter.init);
    Opaque_stack((module Faint_counter), Faint_counter.init);
    Opaque_stack((module Blink_counter), Blink_counter.init);
    Opaque_stack((module Conceal_counter), Conceal_counter.init);
    Opaque_stack((module Fraktur_counter), Fraktur_counter.init);
    Opaque_stack((module Reverse_counter), Reverse_counter.init);
    Opaque_stack((module Crossed_counter), Crossed_counter.init);
    Opaque_stack((module Framed_counter), Framed_counter.init);
    Opaque_stack((module Italic_counter), Italic_counter.init);
    Opaque_stack((module Encircled_counter), Encircled_counter.init);
    Opaque_stack((module Overlined_counter), Overlined_counter.init);
    Opaque_stack((module Link_stack), Link_stack.init);
  ]

let current_commands (fmt: formatter) : Ocolor_types.command list =
  let rec aux (l: handled_stack list) : Ocolor_types.command list =
    match l with
    | [] -> []
    | Opaque_stack(m, s)::q ->
      let module M = (val m) in
      match M.current_command s with
      | None -> aux q
      | Some cmd -> cmd::aux q
  in
  aux fmt.stacks

let current_styles (fmt: formatter) : Ocolor_types.style list =
  let rec aux (l: handled_stack list) : Ocolor_types.style list =
    match l with
    | [] -> []
    | Opaque_stack(m, s)::q ->
      let module M = (val m) in
      match M.current_command s with
      | None -> aux q
      | Some (Sgr style) -> style::aux q
      | Some (Osc _) -> aux q
  in
  aux fmt.stacks

let seq_of_commands (cmds: Ocolor_types.command list) : seq =
  let rec part styles oscs cmds =
    match cmds with
    | [] -> List.rev styles, List.rev oscs
    | Ocolor_types.Sgr seq::q -> part (seq::styles) oscs q
    | Ocolor_types.Osc seq::q -> part styles (seq::oscs) q
  in
  let styles, oscs = part [] [] cmds in
  let styles = Ocolor_sgr.seq_of_styles styles in
  let oscs = Ocolor_osc.command_string_of_oscs oscs in
  {sgr=Some styles; osc=Some oscs}

let add_resets ({style; link}: reset_what) (seq: seq) : seq =
  let sgr =
    if style then
      match seq.sgr with
      | None -> Some Ocolor_sgr.reset_seq
      | Some (Sgr l) ->
        let Sgr reset_seq = Ocolor_sgr.reset_seq in
        Some (Sgr (reset_seq @ l))
    else
      seq.sgr
  in
  let osc =
    if link then
      match seq.osc with
      | None -> Some Ocolor_osc.reset_osc
      | Some (Osc s) ->
        let Osc reset_osc = Ocolor_osc.reset_osc in
        Some (Osc (reset_osc ^ s))
    else
      seq.osc
  in
  {sgr; osc}

let string_of_seq (seq: seq) : string =
  (match seq.sgr with
   | Some sgr -> Ocolor_sgr.sgr_of_seq sgr
   | None -> ""
  )
  ^
  (match seq.osc with
   | Some osc -> Ocolor_osc.osc_of_seq osc
   | None -> ""
  )

let restore_current_after_reset (reset_what: reset_what) (seq: seq) : string =
  (if reset_what.style then
     match seq.sgr with
     | Some sgr -> Ocolor_sgr.sgr_of_seq sgr
     | None -> ""
   else ""
  )
  ^
  (if reset_what.link then
     match seq.osc with
     | Some osc -> Ocolor_osc.osc_of_seq osc
     | None -> ""
   else ""
  )


let get_current_fg_color (fmt: formatter) : Ocolor_types.color option =
  List.find_map ((function Ocolor_types.Fg c -> Some c | _ -> None)[@warning "-4"]) (current_styles fmt)

let get_current_bg_color (fmt: formatter) : Ocolor_types.color option =
  List.find_map ((function Ocolor_types.Bg c -> Some c | _ -> None)[@warning "-4"]) (current_styles fmt)

let mark_open_tag (fmt: formatter) (tag: Format.tag) : string =
  let mark_open_tag (tag: Format.tag) : string =
    let rec aux (l: handled_stack list) : action * handled_stack list =
      match l with
      | [] -> NothingToDo, []
      | Opaque_stack(m, s)::q ->
        let module M = (val m) in
        match M.analyze tag with
        | None -> let sgr, l = aux q in sgr, Opaque_stack(m, s)::l
        | Some elem ->
          let s, sgr = M.push elem s in
          sgr, Opaque_stack(m, s)::q
    in
    let seq, new_stacks = aux fmt.stacks in
    let () = fmt.stacks <- new_stacks in
    match seq with
    | Do seq -> string_of_seq seq
    | ResetAndApply reset_what -> current_commands fmt |> seq_of_commands |> add_resets reset_what |> restore_current_after_reset reset_what
    | NothingToDo -> ""
  in
  let tags = String.split_on_char ';' tag in
  String.concat "" (List.map mark_open_tag tags)

let mark_close_tag (fmt: formatter) (tag: Format.tag) : string =
  let mark_close_tag (tag: Format.tag) : string =
    let rec aux (l: handled_stack list) : action * handled_stack list =
      match l with
      | [] -> NothingToDo, []
      | Opaque_stack(m, s)::q ->
        let module M = (val m) in
        match M.analyze tag with
        | None -> let sgr, l = aux q in sgr, Opaque_stack(m, s)::l
        | Some _ ->
          let s, sgr = M.pop s in
          sgr, Opaque_stack(m, s)::q
    in
    let seq, new_stacks = aux fmt.stacks in
    let () = fmt.stacks <- new_stacks in
    match seq with
    | Do seq -> string_of_seq seq
    | ResetAndApply reset_what -> current_commands fmt |> seq_of_commands |> add_resets reset_what |> restore_current_after_reset reset_what
    | NothingToDo -> ""
  in
  let tags = String.split_on_char ';' tag in
  String.concat "" (List.map mark_close_tag tags)

let mark_open_stag (fmt: formatter) (stag: Format.stag) : string =
  let open_command (tag: Ocolor_types.command) : string =
    let rec aux (l: handled_stack list) : action * handled_stack list =
      match l with
      | [] -> NothingToDo, []
      | Opaque_stack(m, s)::q ->
        let module M = (val m) in
        match M.analyze_command tag with
        | None -> let sgr, l = aux q in sgr, Opaque_stack(m, s)::l
        | Some elem ->
          let s, sgr = M.push elem s in
          sgr, Opaque_stack(m, s)::q
    in
    let seq, new_stacks = aux fmt.stacks in
    let () = fmt.stacks <- new_stacks in
    match seq with
    | Do seq -> string_of_seq seq
    | ResetAndApply reset_what -> current_commands fmt |> seq_of_commands |> add_resets reset_what |> restore_current_after_reset reset_what
    | NothingToDo -> ""
  in
  match stag with
  | Format.String_tag tag -> mark_open_tag fmt tag
  | Ocolor_styles_tag styles -> String.concat "" (List.map (fun s -> open_command (Sgr s)) styles)
  | Ocolor_style_tag style -> open_command (Sgr style)
  | Ocolor_link_tag (id, link) -> open_command (Osc (Link (id, link)))
  | _ -> ""

let mark_close_stag (fmt: formatter) (stag: Format.stag) : string =
  let close_command (tag: Ocolor_types.command) : string =
    let rec aux (l: handled_stack list) : action * handled_stack list =
      match l with
      | [] -> NothingToDo, []
      | Opaque_stack(m, s)::q ->
        let module M = (val m) in
        match M.analyze_command tag with
        | None -> let sgr, l = aux q in sgr, Opaque_stack(m, s)::l
        | Some _ ->
          let s, sgr = M.pop s in
          sgr, Opaque_stack(m, s)::q
    in
    let seq, new_stacks = aux fmt.stacks in
    let () = fmt.stacks <- new_stacks in
    match seq with
    | Do seq -> string_of_seq seq
    | ResetAndApply reset_what -> current_commands fmt |> seq_of_commands |> add_resets reset_what |> restore_current_after_reset reset_what
    | NothingToDo -> ""
  in
  match stag with
  | Format.String_tag tag -> mark_close_tag fmt tag
  | Ocolor_styles_tag styles -> String.concat "" (List.map (fun s -> close_command (Sgr s)) styles)
  | Ocolor_style_tag style -> close_command (Sgr style)
  | Ocolor_link_tag (id, link) -> close_command (Osc (Link (id, link)))
  | _ -> ""

let make_formatter (fmt: Format.formatter) : formatter =
  let Format.{print_open_stag; print_close_stag; _} = Format.pp_get_formatter_stag_functions fmt () in
  let stacks = init_stacks in
  let fmt = {fmt; stacks} in
  let mark_open_stag = mark_open_stag fmt in
  let mark_close_stag = mark_close_stag fmt in
  let () = Format.pp_set_formatter_stag_functions fmt.fmt Format.{mark_open_stag; mark_close_stag; print_open_stag; print_close_stag} in
  let () = Format.pp_set_mark_tags fmt.fmt true in
  fmt

let prettify_formatter (fmt: Format.formatter) : unit =
  fmt |> make_formatter |> ignore

let formatter_of_buffer (b: Buffer.t) : formatter =
  let fmt = Format.formatter_of_buffer b in
  make_formatter fmt

let raw_formatter_of_buffer (b: Buffer.t) : Format.formatter =
  let fmt = Format.formatter_of_buffer b in
  let () = prettify_formatter fmt in
  fmt

let std_formatter : formatter =
  stdout |> Format.formatter_of_out_channel |> make_formatter

let err_formatter : formatter =
  stderr |> Format.formatter_of_out_channel |> make_formatter

let unwrap_formatter (fmt: formatter) : Format.formatter =
  fmt.fmt

let raw_std_formatter : Format.formatter =
  unwrap_formatter std_formatter

let raw_err_formatter : Format.formatter =
  unwrap_formatter err_formatter

let printf (type a) (f: (a, Format.formatter, unit) format) : a =
  Format.fprintf raw_std_formatter f

let eprintf (type a) (f: (a, Format.formatter, unit) format) : a =
  Format.fprintf raw_err_formatter f

let kasprintf (type a) (type b) (k: string -> a) (f: (b, Format.formatter, unit, a) format4) : b =
  let buf = Buffer.create 512 in
  let fmt = Format.formatter_of_buffer buf in
  let () = prettify_formatter fmt in
  Format.kfprintf (fun fmt -> Format.pp_print_flush fmt (); buf |> Buffer.contents |> k) fmt f

let asprintf (type a) (f: (a, Format.formatter, unit, string) format4) : a =
  kasprintf (fun s -> s) f

let pp_print_flush (fmt: formatter) () : unit =
  Format.pp_print_flush fmt.fmt ()

let pp_open_styles (fmt: Format.formatter) (l: Ocolor_types.style list) : unit =
  Ocolor_styles_tag l |> Format.pp_open_stag fmt

let pp_open_style (fmt: Format.formatter) (s: Ocolor_types.style) : unit =
  pp_open_styles fmt [s]

let pp_open_link (fmt: Format.formatter) (link: string) : unit =
  Ocolor_link_tag (None, link) |> Format.pp_open_stag fmt

let pp_open_link_with_id (id: string) (fmt: Format.formatter) (link: string) : unit =
  Ocolor_link_tag (Some id, link) |> Format.pp_open_stag fmt

let pp_open_pp_link (type a) (pp: Format.formatter -> a -> unit) (fmt: Format.formatter) (link: a) : unit =
  Ocolor_link_tag (None, Format.asprintf "%a" pp link) |> Format.pp_open_stag fmt

let pp_open_pp_link_with_id (type a) (id: string) (pp: Format.formatter -> a -> unit) (fmt: Format.formatter) (link: a) : unit =
  Ocolor_link_tag (Some id, Format.asprintf "%a" pp link) |> Format.pp_open_stag fmt

let pp_close_styles (fmt: Format.formatter) ((): unit) : unit =
  Format.pp_close_stag fmt ()

let pp_close_style (fmt: Format.formatter) ((): unit) : unit =
  pp_close_styles fmt ()

let pp_close_link (fmt: Format.formatter) ((): unit) : unit =
  Format.pp_close_stag fmt ()

let pp_close_link_with_id (fmt: Format.formatter) ((): unit) : unit =
  Format.pp_close_stag fmt ()

let pp_close_pp_link (fmt: Format.formatter) ((): unit) : unit =
  Format.pp_close_stag fmt ()

let pp_close_pp_link_with_id (fmt: Format.formatter) ((): unit) : unit =
  Format.pp_close_stag fmt ()

let pp_link (type a) (pp_link: Format.formatter -> a -> unit) (pp: Format.formatter -> a -> unit) (fmt: Format.formatter) (a: a) : unit =
  Format.fprintf fmt "%a%a%a" (pp_open_pp_link pp_link) a pp a pp_close_pp_link ()

module StylingPrettyPrinters =
  Ocolor_pp.BuildPrettyPrinters
    (struct
      type formatter = Format.formatter
      let fprintf = Format.fprintf
      let pp_open_styles = pp_open_styles
      let pp_close_styles = pp_close_styles
    end)
include StylingPrettyPrinters

module NonStylingPrettyPrinters =
  Ocolor_pp.BuildPrettyPrinters
    (struct
      type formatter = Format.formatter
      let fprintf = Format.fprintf
      let pp_open_styles = fun _ _ -> ()
      let pp_close_styles = fun _ _ -> ()
    end)
