open Ocolor_osc
open Ocolor_sgr
open Ocolor_types

let sgr_regex : Str.regexp =
  Str.regexp "\x1b\\[\\([0-9;]*\\)m"

let link_regex : Str.regexp =
  Str.regexp "\x1b\\]8;;\\([^\x1b]*\\)\x1b\\\\"

let make_esc_visible (s: string) : string =
  let sgr_template = (sgr_of_style (Fg (C4 hi_green)))^"\\1:"^(sgr_of_style Reset) in
  let link_template = (sgr_of_style (Fg (C4 hi_yellow)))^"<\\1>"^(sgr_of_style Reset) in
  s
  |> Str.global_replace sgr_regex sgr_template
  |> Str.global_replace link_regex link_template

let (~>) l = sgr_of_seq (Sgr l)

let sgr_of_seqs (l: int list list) : string =
  l |> List.map (~>) |> String.concat ""

let (~~>) = sgr_of_seqs

let (~!) l = command_string_of_link None l |> osc_of_seq

let rl = reset_osc |> osc_of_seq
