import Array "mo:core/Array";
import Nat "mo:core/Nat";
import Text "mo:core/Text";

/// Sample documents shared by the benchmarks, so that `Parse` and `Stringify`
/// measure the same inputs.
///
/// The kinds are split by value type rather than by document shape because that
/// is where the cost actually differs: numbers with a fraction or exponent go
/// through an exact big-integer conversion, while everything else does not.
module Documents {

  public let kinds = ["integers", "floats", "strings", "escapes", "literals", "objects"];
  public let sizes = ["100", "1000", "10000"];

  /// One document of `kind` holding `count` values.
  public func make(kind : Text, count : Nat) : Text {
    let elements = Array.tabulate<Text>(count, func i = element(kind, i));
    "[" # elements.values().join(",") # "]"
  };

  func element(kind : Text, i : Nat) : Text {
    switch kind {
      case "integers" (i * 7919).toText();
      // A fraction on every value, so each one takes the decimal-to-double path.
      case "floats" (i.toText() # "." # (i % 997).toText());
      // A two-character escape and some non-ASCII, since both cost more than
      // plain bytes.
      case "strings" {
        if (i % 8 == 0) "\"item \\\" café " # i.toText() # "\"" else "\"item-" # i.toText() # "\""
      };
      // The same non-ASCII written as a `\u` escape instead of the character
      // itself, which has to be decoded to a code point and re-encoded as UTF-8.
      // Split out from `strings` because it is the one thing in this corpus that
      // `serde` rejects outright, so `Compare` leaves the kind out.
      case "escapes" {
        if (i % 8 == 0) "\"item \\u00e9 " # i.toText() # "\"" else "\"item-" # i.toText() # "\""
      };
      case "literals" {
        switch (i % 3) {
          case 0 "true";
          case 1 "false";
          case _ "null";
        }
      };
      case "objects" {
        "{\"id\":" # i.toText() # ",\"name\":\"n" # i.toText() # "\",\"ok\":" # (if (i % 2 == 0) "true" else "false") # "}"
      };
      case _ "null";
    }
  };

  /// Every document, indexed as `[kind][size]` to match the benchmark tables.
  public func all() : [[Text]] {
    Array.tabulate<[Text]>(
      kinds.size(),
      func kindIndex = Array.tabulate<Text>(
        sizes.size(),
        func sizeIndex {
          let ?count = Nat.fromText(sizes[sizeIndex]) else return "";
          make(kinds[kindIndex], count)
        }
      )
    )
  };

};
