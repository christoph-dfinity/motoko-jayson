// Nested implicit search means this is a single import
import Jayson "../src";

// Primitives just work
assert 2.toJson() == "2";
assert "Hello".toJson() == "\"Hello\"";

// Derivation for array, opt (easy to extend to core data types (List/Map etc))
assert (null : ?Nat).toJson() == "null";
assert (?10).toJson() == "10";
assert [-1, 2, 3].toJson() == "[-1,2,3]";

// Records via builder. Could probably derive some of this with record implicits,
// but `optField` requires custom logic either way.
type User = { name : Text; age : Nat; nick : ?Text; likes: [Text] };
module User {
  public func encodeJson(self : User) : Text {
    Jayson.encodeRecord()
      .field("name", self.name)
      .field("age", self.age)
      .optField("nick", self.nick)
      .field("likes", self.likes)
      .build()
  };

  public func decodeJson(json : Text) : ?User = do? {
    let fields = Jayson.decodeRecord(json)!;
    let name = fields.decodeField<Text>("name")!;
    let age = fields.decodeField<Nat>("age")!;
    let nick = fields.decodeOptField<Text>("nick")!;
    // Unfortunately implicit derivation can't figure this one out. Revisit with Kamil?
    let likes = fields.decodeField<[Text]>("likes", func t = Jayson.Array.decodeJson(t, Jayson.Text.decodeJson))!;
    // Broken:
    // let nick = fields.decodeField<?Text>("nick")!;
    // Need to explicitly provide implicits:
    // let nick = fields.decodeField<?Text>("nick", func t = Jayson.Option.decodeJson(t, Jayson.Text.decodeJson))!;
    { name; age; nick; likes }
  };
};

let userFoo : User = { name = "Mr. Foo"; age = 42; nick = null; likes = [] };
let userBar : User = { name = "Mr. Bar"; age = 42; nick = ?"Bar"; likes = [] };
assert userFoo.toJson() == "{\"name\":\"Mr. Foo\",\"age\":42,\"likes\":[]}";
assert userBar.toJson() == "{\"name\":\"Mr. Bar\",\"age\":42,\"nick\":\"Bar\",\"likes\":[]}";

// Once decoding for a record type has been defined, it can participate in implicit derivation
let users = [userFoo, userBar];
assert users.toJson() == "[" # userFoo.toJson() # "," # userBar.toJson() # "]";

let decodedFoo : ?User = User.decodeJson(userFoo.toJson());
assert decodedFoo == ?userFoo;
let decodedBar : ?User = User.decodeJson(userBar.toJson());
assert decodedBar == ?userBar;
