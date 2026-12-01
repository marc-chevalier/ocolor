open OUnit

open Ocolor_format

open Ocolor_test_lib

let _test_format_link : test =
    let test_cases : (string * (Format.formatter -> unit) * string) list = [
      "literal", (fun fmt -> Format.fprintf fmt "a@{<link:http://example.com>b@}c"), "a"^ ~!"http://example.com" ^"b"^ rl ^"c";
      "as_stag", (fun fmt -> Format.fprintf fmt "a%ab%ac" Format.pp_open_stag (Ocolor_link_tag (None, "http://example.com")) Format.pp_close_stag ()), "a"^ ~!"http://example.com" ^"b"^ rl ^"c";
      "nested", (fun fmt -> Format.fprintf fmt "a@{<link:http://example.com>b@{<link:http://example.org>c@}d@}e"), "a"^ ~!"http://example.com" ^"b"^ ~!"http://example.org" ^"c" ^ ~!"http://example.com" ^ "d" ^ rl ^ "e";
      "style_reset", (fun fmt -> Format.fprintf fmt "a@{<link:http://example.com>b@{<faint>c@}d@}e"), "a"^ ~!"http://example.com" ^"b" ^ ~> [2] ^ "c" ^ ~> [0] ^ "d" ^ rl ^"e";
    ]
    in
    let test (name, f, standard : string * (Format.formatter -> unit) * string) : test =
      let case () =
        assert_equal
          ~cmp:(fun x y -> String.compare x y = 0)
          ~printer:(fun x -> Format.asprintf "%s  |  %s" (make_esc_visible x) x)
          ~pp_diff:(fun fmt (a, b) -> Format.fprintf fmt "%s != %s" (make_esc_visible a) (make_esc_visible b))
          standard
          (asprintf "%t" f)
      in
      name >:: case
    in
    "pair" >::: List.map test test_cases

let test_format_link : test =
  let suite =
    "link" >::: [
      _test_format_link;
    ]
  in
  suite