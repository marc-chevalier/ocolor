type osc = Ocolor_types.osc =
  | Link of string
type osc_seq = string

let esc = "\x1b"
let st = esc ^ "\\"
let osc_intro = esc ^ "]"

let reset_link = osc_intro ^ "8;;" ^ st
let reset_osc = reset_link

let command_string_of_link (link: string) : string =
  let link_intro = osc_intro ^ "8;;" in
  link_intro ^ link ^ st

let command_string_of_osc (osc: osc) : string =
  match osc with
  | Link link -> command_string_of_link link

let command_string_of_oscs (oscs: osc list) : string =
  List.map command_string_of_osc oscs |> String.concat ""