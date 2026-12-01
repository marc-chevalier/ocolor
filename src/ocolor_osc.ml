type osc = Ocolor_types.osc =
  | Link of string option * string
type osc_seq = Osc of string

let esc = "\x1b"
let st = esc ^ "\\"
let osc_intro = esc ^ "]"

let reset_link = Osc (osc_intro ^ "8;;" ^ st)
let reset_osc = Osc (osc_intro ^ "8;;" ^ st)

let command_string_of_link (id: string option) (link: string) : string =
  let link_intro =
    match id with
    | None -> osc_intro ^ "8;;"
    | Some id -> osc_intro ^ "8;id=" ^ id ^ ";"
  in
  link_intro ^ link ^ st

let command_string_of_osc (osc: osc) : string =
  match osc with
  | Link (id, link) -> command_string_of_link id link

let command_string_of_oscs (oscs: osc list) : osc_seq =
  Osc (List.map command_string_of_osc oscs |> String.concat "")

let command_string_of_link (id: string option) (link: string) : osc_seq =
  Osc (command_string_of_link id link)

let osc_of_seq (Osc s: osc_seq) : string = s