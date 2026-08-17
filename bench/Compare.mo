import Array "mo:core/Array";
import Nat "mo:core/Nat";
import Documents "Documents";

/// Column layout shared by the benchmarks that put this library next to
/// [`serde`](https://mops.one/serde), so that the two always line up the same
/// way.
///
/// There is one column per (size, library) pair, in that order, so the two
/// libraries sit next to each other at every size and a row reads left to right
/// as a direct comparison.
module Compare {

  public let libraries = ["jayson", "serde"];

  /// The document kinds of `Documents` that both libraries accept, which is all
  /// of them but `escapes`: `serde` has no support for `\uXXXX` at all and
  /// rejects any document containing one, so there is nothing to time against.
  public let kinds = ["integers", "floats", "strings", "literals", "objects"];

  /// Element counts, which are smaller than the ones `Parse.bench.mo` uses on
  /// its own. `serde` parses by recursing once per character of the document, so
  /// it exhausts the stack on inputs this library still handles; these are the
  /// sizes both libraries survive.
  public let sizes = [100, 1000];

  public func cols() : [Text] {
    Array.tabulate<Text>(
      sizes.size() * libraries.size(),
      func col = libraries[library(col)] # " " # sizes[size(col)].toText()
    )
  };

  /// Which library column `col` belongs to, as an index into `libraries`.
  public func library(col : Nat) : Nat = col % libraries.size();

  /// Which element count column `col` belongs to, as an index into `sizes`.
  public func size(col : Nat) : Nat = col / libraries.size();

  /// The documents the comparisons run on, indexed as `[kind][size]` to match
  /// the benchmark tables.
  public func documents() : [[Text]] {
    Array.tabulate<[Text]>(
      kinds.size(),
      func kind = Array.tabulate<Text>(
        sizes.size(),
        func size = Documents.make(kinds[kind], sizes[size])
      )
    )
  };

};
