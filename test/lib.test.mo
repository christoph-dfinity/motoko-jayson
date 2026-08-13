// @testmode wasi
// Implicit resolution only looks at the direct fields of the modules in scope —
// one hop, no recursion into nested modules. So every instance lives in its own
// file and a program imports the ones it uses. Nothing can stand in for these
// imports: a module holds at most one field named `encodeJson`, so `../src`
// cannot re-export more than one instance.
import Jayson "../src";
import TextJson "../src/TextJson";
import BoolJson "../src/BoolJson";
import NatJson "../src/NatJson";
import IntJson "../src/IntJson";
import FloatJson "../src/FloatJson";
import OptionJson "../src/OptionJson";
import ArrayJson "../src/ArrayJson";
import RecordJson "../src/RecordJson";
import VariantJson "../src/VariantJson";
import UnitJson "../src/UnitJson";
import Tuple2Json "../src/Tuple2Json";
import Tuple3Json "../src/Tuple3Json";
import Tuple10Json "../src/Tuple10Json";

// Primitives just work
assert 2.toJson() == "2";
assert "Hello".toJson() == "\"Hello\"";
assert true.toJson() == "true";

// Escaping comes for free from `stringify`, so text containing JSON syntax
// survives a roundtrip
assert "a\"b\\c\n".toJson() == "\"a\\\"b\\\\c\\n\"";
assert Jayson.fromJson<Text>("a\"b\\c\n".toJson()) == ?"a\"b\\c\n";

// So does the shortest-roundtrip float formatting. These are the magnitudes
// `Float.toText` cannot represent at all: in compiled wasm it is fixed-point, so
// `1e-78` would come out as `0.000000`.
assert (0.1).toJson() == "0.1";
assert (1e-78).toJson() == "1e-78";
assert (1e21).toJson() == "1e+21";
assert Jayson.fromJson<Float>((1e-78).toJson()) == ?1e-78;

// Derivation for array, opt. Extending this to the core data types is one more
// file each, in the same shape as `ArrayJson`: a `List`/`Map` instance whose own
// element codec is implicit.
assert (null : ?Nat).toJson() == "null";
assert (?10).toJson() == "10";
assert [-1, 2, 3].toJson() == "[-1,2,3]";
assert [true, false].toJson() == "[true,false]";

// Records and variants encode without an instance of their own: the compiler
// takes them apart and the instances above encode the parts. Fields come out
// lexicographically, whatever order the type declares them in.
type Pet = { name : Text; age : Nat };
assert ({ name = "Rex"; age = 3 } : Pet).toJson() == "{\"age\":3,\"name\":\"Rex\"}";
assert ({ at = ((1, 2) : (Nat, Nat)); tags = ["a"] }).toJson() == "{\"at\":[1,2],\"tags\":[\"a\"]}";

// Tuples are an instance per arity rather than a derivation, so unlike records
// they decode as well as encode. An array of the wrong length is not a tuple.
assert ((1, "a") : (Nat, Text)).toJson() == "[1,\"a\"]";
assert ((1, 2.5, true) : (Nat, Float, Bool)).toJson() == "[1,2.5,true]";
assert Jayson.fromJson<(Nat, Text)>("[1,\"a\"]") == ?(1, "a");
assert Jayson.fromJson<(Nat, Text, Bool)>("[1,\"a\",true]") == ?(1, "a", true);
assert Jayson.fromJson<(Nat, Text)>("[1]") == null;
assert Jayson.fromJson<(Nat, Text)>("[1,\"a\",2]") == null;
assert Jayson.fromJson<(Nat, Text)>("[1,2]") == null;
assert Jayson.fromJson<(Nat, Text)>("{}") == null;
// And they nest in both directions, like any other codec
assert Jayson.fromJson<[(Nat, ?Text)]>("[[1,\"a\"],[2,null]]") == ?[(1, ?"a"), (2, null)];
// Ten elements is as far as the instances go
type Ten = (Nat, Nat, Nat, Nat, Nat, Nat, Nat, Nat, Nat, Nat);
let ten : Ten = (1, 2, 3, 4, 5, 6, 7, 8, 9, 10);
assert ten.toJson() == "[1,2,3,4,5,6,7,8,9,10]";
assert Jayson.fromJson<Ten>("[1,2,3,4,5,6,7,8,9,10]") == ?ten;

// Variants are externally tagged, and a case with no payload needs `UnitJson`
type Shape = { #circle : Float; #rect : (Float, Float) };
assert (#circle(1.0) : Shape).toJson() == "{\"circle\":1.0}";
assert (#rect(2.0, 3.0) : Shape).toJson() == "{\"rect\":[2.0,3.0]}";
type Colour = { #red; #green };
assert (#red : Colour).toJson() == "{\"red\":null}";

// Derivation recurses, so a type that refers to itself through a container works
type Tree = { #leaf : Nat; #node : [Tree] };
assert (#node([#leaf(1), #node([])]) : Tree).toJson() == "{\"node\":[{\"leaf\":1},{\"node\":[]}]}";

// A hand-written instance wins over derivation, which is what a record wanting
// `optField` needs: a derived encoder writes `nick` out as null rather than
// dropping it. Decoding never derives, so `decodeJson` is written out regardless.
type User = { name : Text; age : Nat; nick : ?Text; likes: [Text] };
module User {
  // Encoding builds a `Json` value; rendering it is `toJson`'s job, so escaping
  // and number formatting are not this function's problem either.
  public func encodeJson(self : User) : Jayson.Json {
    Jayson.encodeRecord()
      .field("name", self.name)
      .field("age", self.age)
      .optField("nick", self.nick)
      .field("likes", self.likes)
      .build()
  };

  // Decoding likewise starts from a `Json` value, so the grammar is
  // `Json.parse`'s problem and this only has to match shapes.
  public func decodeJson(json : Jayson.Json) : ?User = do? {
    let fields = Jayson.decodeRecord(json)!;
    let name = fields.decodeField<Text>("name")!;
    let age = fields.decodeField<Nat>("age")!;
    let nick = fields.decodeOptField<Text>("nick")!;
    let likes = fields.decodeField<[Text]>("likes")!;
    { name; age; nick; likes }
  };
};

let userFoo : User = { name = "Mr. Foo"; age = 42; nick = null; likes = [] };
let userBar : User = { name = "Mr. Bar"; age = 42; nick = ?"Bar"; likes = [] };
assert userFoo.toJson() == "{\"name\":\"Mr. Foo\",\"age\":42,\"likes\":[]}";
assert userBar.toJson() == "{\"name\":\"Mr. Bar\",\"age\":42,\"nick\":\"Bar\",\"likes\":[]}";

// Field names come from the caller rather than from a Motoko field name, so they
// can be arbitrary text. They reach `#Object` verbatim; escaping them is
// `stringify`'s job, not the builder's.
let odd = Jayson.encodeRecord().field("a\"b", true).build();
assert odd == #Object([("a\"b", #Bool(true))]);
assert (do? { Jayson.decodeRecord(odd)!.decodeField<Bool>("a\"b")! }) == ?true;

// Once decoding for a record type has been defined, it can participate in implicit derivation
let users = [userFoo, userBar];
assert users.toJson() == "[" # userFoo.toJson() # "," # userBar.toJson() # "]";

// `fromJson` parses the text and hands the value to the implicit decoder
let decodedFoo : ?User = Jayson.fromJson<User>(userFoo.toJson());
assert decodedFoo == ?userFoo;
let decodedBar : ?User = Jayson.fromJson<User>(userBar.toJson());
assert decodedBar == ?userBar;

// Whitespace, key order and escapes are the parser's problem, not the decoder's
let decodedSpaced : ?User = Jayson.fromJson<User>(
  "{ \"likes\" : [\"\\u0041\", \"b\"] , \"age\" : 7 , \"name\" : \"Mr. Foo\" }"
);
assert decodedSpaced == ?{ name = "Mr. Foo"; age = 7; nick = null; likes = ["A", "b"] };

// A field of the wrong shape fails, rather than decoding to something arbitrary
assert Jayson.fromJson<User>("{\"name\":42,\"age\":7,\"likes\":[]}") == null;
assert Jayson.fromJson<User>("{\"name\":\"Foo\",\"age\":-7,\"likes\":[]}") == null;
// So does a malformed document, and one that is not an object at all
assert Jayson.fromJson<User>("{\"name\":\"Foo\",") == null;
assert Jayson.fromJson<User>("[]") == null;

// Nested containers decode by derivation, same as they encode
assert Jayson.fromJson<[[Int]]>("[[1,-2],[]]") == ?[[1, -2], []];
assert Jayson.fromJson<?Text>("null") == ?(null : ?Text);
assert Jayson.fromJson<[?Text]>("[\"a\",null]") == ?[?"a", null];
// A field written without a fraction still decodes as a Float, at any magnitude
assert Jayson.fromJson<Float>("1e2") == ?100.0;
assert Jayson.fromJson<Float>("100") == ?100.0;
assert Jayson.fromJson<Float>("123456789012345678901234567890") == ?1.2345678901234568e29;
assert Jayson.fromJson<[User]>(users.toJson()) == ?users;