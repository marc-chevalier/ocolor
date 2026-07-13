type osc = Ocolor_types.osc =
  | Link of string
type osc_seq = Osc of string

let esc = "\x1b"
let st = esc ^ "\\"
let osc_intro = esc ^ "]"

let reset_link = Osc (osc_intro ^ "8;;" ^ st)
let reset_osc = Osc (osc_intro ^ "8;;" ^ st)

let command_string_of_link (link: string) : string =
  let link_intro = osc_intro ^ "8;;" in
  link_intro ^ link ^ st

let command_string_of_osc (osc: osc) : string =
  match osc with
  | Link link -> command_string_of_link link

let command_string_of_oscs (oscs: osc list) : osc_seq =
  Osc (List.map command_string_of_osc oscs |> String.concat "")

let command_string_of_link (link: string) : osc_seq =
  Osc (command_string_of_link link)

let osc_of_seq (Osc s: osc_seq) : string = s