# @oberon/protobuf

Reads and writes [Protocol Buffers](https://protobuf.dev/programming-guides/encoding/) messages in Oberon-07z. You name each field by its
number, and the name of the call has the type from the `.proto` file. **There is no `.proto` compiler: you write these calls by hand.**
[From a .proto file to a program](#from-a-proto-file-to-a-program) shows how, and when that is not worth it.

```oberon
MODULE Main;
(* message Person { string name = 1; int32 age = 2; repeated string emails = 3; } *)
IMPORT P := Protobuf, C := IO.Console, Text;

PROCEDURE Say(s: STRING);
VAR ignored: INTEGER;
BEGIN ignored := C.PrintLine(s)
END Say;

PROCEDURE main(): INTEGER;
VAR b: P.Builder; data: BYTES; person: P.Message; name: STRING; emails: P.Strings; age, i, at, status: INTEGER;
BEGIN
  P.PutString(b, 1, "Ada"); P.PutInt32(b, 2, 36);
  P.PutString(b, 3, "ada@example.org"); P.PutString(b, 3, "countess@example.org");
  status := P.Finish(b, data);                                  (* data is what you send *)

  IF status = P.Ok THEN status := P.Parse(data, person, at) END;
  IF status = P.Ok THEN status := P.GetString(person, 1, name) END;
  IF status = P.Ok THEN status := P.GetInt32(person, 2, age) END;
  IF status = P.Ok THEN status := P.GetStrings(person, 3, emails) END;
  IF status # P.Ok THEN Say(P.Describe(status))
  ELSE
    Say(name + ", " + Text.FromInt(age));
    FOR i := 0 TO P.Count(emails) - 1 DO Say(P.StringAt(emails, i)) END
  END
RETURN status END main;
END Main.
```

It prints:

```text
Ada, 36
ada@example.org
countess@example.org
```

## Install

The commands below use a Unix shell. Gritpack shows you the [Oberon](https://oberonlang.org) compiler licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/protobuf 1.0.0
gritpack add @oberon/stdlib 1.0.0
```

Then put the program above in `src/main.ob` and run it with `oberon run`. You need Oberon 1.2.0 or later.

| You have | Use |
|---|---|
| A whole message as `BYTES`, to read or to build | `Protobuf` |
| Input in pieces, or no heap | `Protobuf.Reader` |
| An array of your own to write into, or no heap | `Protobuf.Writer` |

## From a .proto file to a program

1. Write one constant for each field, with its number.
2. Write a procedure for each message that puts its fields, one that gets them, or both. It has one line for each field. The tables say which.
3. Read one message that another program made, and let another program read one of yours. **Nothing else finds a wrong number or a wrong
   type.** The data says only roughly which type a field has: an `sint32` that is read as `int32` gives another number, and status `Ok`.

This is good work for a few messages with some dozen fields. For a large `.proto` file, or one that changes often, it is too much to write
and to keep right by hand: use a language with a `.proto` compiler there. The library does not check your program against the file.

| In the `.proto` file | Write | Read |
|---|---|---|
| `int32` `int64` `uint32` `sint32` `sint64` `fixed32` `sfixed32` `sfixed64`, an INTEGER | `PutInt32(b, n, x)` ... | `GetInt32(m, n, x)` ... |
| `uint64` `fixed64`, a UINT64 | `PutUInt64`, `PutFixed64` | `GetUInt64`, `GetFixed64` |
| the same, as an INTEGER | `PutUInt64FromInt`, `PutFixed64FromInt` | `GetUInt64AsInt`, `GetFixed64AsInt` |
| `float` `double`, a REAL | `PutFloat`, `PutDouble` | `GetFloat`, `GetDouble` |
| `bool`, a BOOLEAN | `PutBool` | `GetBool` |
| `string`, a STRING; `bytes`, a BYTES | `PutString`, `PutBytes` | `GetString`, `GetBytes` |
| an enum | `PutEnum`, with the number of the value | `GetEnum` |
| a message | `BeginMessage`, its fields, `EndMessage` | `GetMessage`, then its fields from that |
| `optional` | put it only if you have it | `Has` tells whether it was sent |
| `repeated` numbers | fill a list, then `PutInt32s` and so on | `GetInt32s` and so on, `Count`, `IntAt` |
| `repeated` strings, bytes, messages | put each, one after the other | `GetStrings`, `GetByteStrings`, `GetMessages` |
| `map<K, V>` | for each entry a message with the fields `Key` and `Value` | `GetMessages`, then `GetEntry` or `MessageAt` |
| `oneof` | put only one of the members | `LastOf` tells which was sent, [also for three or more](#oneof) |

For example this file, with everything but `bytes` and reals:

```proto
enum Status { OPEN = 0; PAID = 1; }
message Line  { string name = 1; int32 count = 2; }
message Order { uint32 id = 1; string customer = 2; repeated Line lines = 3; repeated sint32 ratings = 4;
                map<string, int64> stock = 5; Status status = 6; optional string note = 7;
                oneof payment { string card = 8; bool cash = 9; } }
```

becomes this program:

```oberon
MODULE Main;
IMPORT P := Protobuf, C := IO.Console, Text;

CONST
  (* Order *)
  Id = 1; Customer = 2; Lines = 3; Ratings = 4; Stock = 5; Status = 6; Note = 7; Card = 8; Cash = 9;
  (* Line *)
  Name = 1; Count = 2;
  (* the values of Status *)
  Open = 0; Paid = 1;

PROCEDURE Say(s: STRING);
VAR ignored: INTEGER;
BEGIN ignored := C.PrintLine(s)
END Say;

PROCEDURE PutLine(VAR b: P.Builder; name: STRING; count: INTEGER);
BEGIN P.BeginMessage(b, Lines); P.PutString(b, Name, name); P.PutInt32(b, Count, count); P.EndMessage(b)
END PutLine;

PROCEDURE Build(VAR message: BYTES): INTEGER;
VAR b: P.Builder; ratings: P.Ints; status: INTEGER;
BEGIN
  P.PutUInt32(b, Id, 1207); P.PutString(b, Customer, "Ada");
  PutLine(b, "tea", 2); PutLine(b, "milk", 1);                                                  (* repeated messages: one after the other *)
  P.AddInt(ratings, 5); P.AddInt(ratings, -1); P.PutSInt32s(b, Ratings, ratings);               (* repeated numbers: one list *)
  P.BeginMessage(b, Stock); P.PutString(b, P.Key, "tea"); P.PutInt64(b, P.Value, 40); P.EndMessage(b);    (* each entry of a map *)
  P.PutEnum(b, Status, Paid); P.PutString(b, Card, "4711");
  status := P.Finish(b, message);
  IF status # P.Ok THEN Say("field " + P.FailedField(b) + ": " + P.Describe(status)) END
RETURN status
END Build;

PROCEDURE ShowLine(line: P.Message): INTEGER;
VAR name: STRING; count, status: INTEGER;
BEGIN
  status := P.GetString(line, Name, name);
  IF status = P.Ok THEN status := P.GetInt32(line, Count, count) END;
  IF status = P.Ok THEN Say("  " + Text.FromInt(count) + " x " + name) END
RETURN status
END ShowLine;

PROCEDURE Show(order: P.Message): INTEGER;
VAR line, entry: P.Message; lines, stock: P.Messages; ratings: P.Ints; customer, note, card: STRING; status, state, i, sum, tea: INTEGER;
BEGIN
  status := P.GetString(order, Customer, customer);
  IF status = P.Ok THEN status := P.GetMessages(order, Lines, lines) END;
  IF status = P.Ok THEN status := P.GetSInt32s(order, Ratings, ratings) END;
  IF status = P.Ok THEN status := P.GetMessages(order, Stock, stock) END;
  IF status = P.Ok THEN status := P.GetEnum(order, Status, state) END;
  IF status = P.Ok THEN status := P.GetString(order, Note, note) END;
  IF status = P.Ok THEN
    IF ~P.Has(order, Note) THEN note := "(none)" END;                                           (* optional: absent is not empty *)
    FOR i := 0 TO P.Count(ratings) - 1 DO sum := sum + P.IntAt(ratings, i) END;
    Say(customer + ", rating " + Text.FromInt(sum) + ", note " + note);
    i := 0;
    WHILE (status = P.Ok) & (i < P.Count(lines)) DO P.MessageAt(lines, i, line); status := ShowLine(line); INC(i) END
  END;
  IF status = P.Ok THEN
    status := P.GetEntry(stock, "tea", entry);
    IF status = P.Ok THEN status := P.GetInt64(entry, P.Value, tea) ELSIF status = P.Missing THEN status := P.Ok END
  END;
  IF status = P.Ok THEN Say("tea in stock: " + Text.FromInt(tea)) END;
  IF status = P.Ok THEN
    CASE P.LastOf(order, Card, Cash) OF                                                        (* oneof: the member that was sent last *)
      Card: status := P.GetString(order, Card, card); IF status = P.Ok THEN Say("card " + card) END
    | Cash: Say("cash")
    | 0: Say("not chosen")
    END;
    IF state = Paid THEN Say("paid") ELSIF state = Open THEN Say("open") ELSE Say("status " + Text.FromInt(state)) END
  END
RETURN status
END Show;

PROCEDURE main(): INTEGER;
VAR message: BYTES; order: P.Message; status, at: INTEGER;
BEGIN
  status := Build(message);
  IF status = P.Ok THEN
    status := P.Parse(message, order, at);
    IF status = P.Ok THEN status := Show(order); IF status # P.Ok THEN Say(P.Describe(status)) END
    ELSE Say(P.Describe(status) + " Byte " + Text.FromInt(at))
    END
  END
RETURN status END main;
END Main.
```

It prints:

```text
Ada, rating 4, note (none)
  2 x tea
  1 x milk
tea in stock: 40
card 4711
paid
```

## Building

A new `Builder` is ready. The `Put` calls have no status: the builder keeps the first mistake and ignores what follows, and `Finish` gives
it. `FailedField(b)` then says where it was: `3.2` is field 2 in the message of field 3. `Finish` empties the builder in every case, and changes
your variable only on `Ok`. `Reset` empties it without a result.

- **Zero is written too.** Other proto3 programs leave out a field that has the value zero, unless it is `optional`. Readers treat both
  alike.
- **A number that the type cannot hold is an `Overflow`.** Nothing is cut off. `PutFloat` rounds to the nearest float, and a finite number
  beyond the largest float is an `Overflow` too.
- **Repeated numbers** go out packed, in one field, and an empty list puts nothing. For the unpacked form call `PutInt32` for each.
- **The same calls give the same bytes.** Fields keep the order of your calls, and tags, lengths and numbers have their shortest form.
  Another program can write the same message in other bytes, so do not compare messages by their bytes.

`PutMessage` puts a message that you have read into a field, and `PutFields` appends all its fields.

## Reading

`Parse(data, message, errorAt)` checks a whole message. If it does not return `Ok`, `message` is unchanged and `errorAt` is the offset of the
field that is wrong, or the length of the data after `Truncated`. After `Ok` it is -1. No bytes at all are a message without fields.

A `Get` call that does not return `Ok` leaves its variable unchanged. The rules are those of protobuf:

- **An absent field has the default value**: 0, `FALSE`, an empty string or list, and `Ok`. It has to be so, because proto3 programs do not send
  zeros. `Has(m, n)` tells whether a field was sent. A proto2 field with another default needs that, and also a proto2 enum whose first value is
  not 0. A `required` field that is not there is no failure here: check it with `Has`.
- **An absent message is `Missing`**, so that a program that follows messages inside each other comes to an end.
- **The last one counts** if a single value was sent several times.
- **The parts of a message are merged** if it was sent several times. Each part has to be a message by itself.
- **Lists have all elements** in the order in which they were sent, packed, unpacked or some of each.
- **`int32`, `uint32`, `sint32` and enums keep the low 32 bits** of a longer number. A `bool` is TRUE for any number but 0.
- **Longer forms of a number than needed** are read, up to ten bytes. That includes tags and lengths, where `protoc` refuses more than five.
- **In a map** the last entry with a key counts, and an entry without a key or a value has the default for it.
- **An enum** can have a number that you do not know.

Some things are stricter than in other implementations, so that no damage passes unseen:

- A field with a wire type that does not fit is a `WrongType`, also if another copy of it fits. Others treat it as unknown. A packed field that
  you read as one value is also a `WrongType`.
- `GetString` gives `InvalidUTF8` if any copy of the field is not UTF-8. `GetBytes` gives the bytes of such a string.
- A tenth byte of a number with more than one bit is `Corrupt`. Some others ignore those bits.

`Parse` cannot tell a nested message from a string, because the data does not say. So `GetMessage`, `GetMessages` and `GetString`
check their contents when you ask. To learn where a nested message is damaged, call `GetBytes` and then `Parse`.

Messages and lists are plain values: assign them, keep them, never close them. A list of strings, bytes or messages shares the bytes of the
message that it comes from, so a small list can keep a large message in memory. **Like an array, a list traps on an index outside
0 .. Count - 1.** Nothing else traps, whatever the data is, except that memory runs out.

Each `Get` call reads the whole message once. For a message with very many different fields, go through it with `NextField` and a `CASE` on the
number: `field` is a message with only that one field, and you ask it with the same `Get` calls.

### Lists

| Type | Holds | Fill | Read |
|---|---|---|---|
| `Ints` | INTEGER | `AddInt` | `IntAt` |
| `Words` | UINT64 | `AddWord` | `WordAt` |
| `Reals` | REAL | `AddReal` | `RealAt` |
| `Bools` | BOOLEAN | `AddBool` | `BoolAt` |
| `Strings`, `ByteStrings` | STRING, BYTES | | `StringAt`, `BytesAt` |
| `Messages` | Message | | `MessageAt`, `GetEntry` |

A new list is empty, and `Count` works for each of them. `GetEntry(entries, "tea", entry)` finds an entry of a map with string keys, or
gives `Missing`. For other keys go through the entries with `MessageAt`. **Do that also if you look for many keys in one map**: each `GetEntry` reads
all entries, so the work for many lookups grows with the square of the size of the map.

### Oneof

`LastOf(m, a, b)` gives the one of two field numbers that was sent last, or 0 if neither was. For three or more members put the calls into each
other:

```oberon
MODULE Main;
(* message Payment { oneof way { string card = 1; bool cash = 2; string voucher = 3; string transfer = 4; } } *)
IMPORT P := Protobuf, C := IO.Console;

CONST Card = 1; Cash = 2; Voucher = 3; Transfer = 4;

PROCEDURE Way(m: P.Message): INTEGER;
RETURN P.LastOf(m, P.LastOf(m, P.LastOf(m, Card, Cash), Voucher), Transfer)
END Way;

PROCEDURE main(): INTEGER;
VAR b: P.Builder; data: BYTES; m: P.Message; at, status, ignored: INTEGER; way: STRING;
BEGIN
  P.PutBool(b, Cash, TRUE); status := P.Finish(b, data);
  IF status = P.Ok THEN status := P.Parse(data, m, at) END;
  IF status # P.Ok THEN way := P.Describe(status)
  ELSE
    CASE Way(m) OF
      Card: way := "card" | Cash: way := "cash" | Voucher: way := "voucher" | Transfer: way := "transfer"
    | 0: way := "not chosen"
    END
  END;
  ignored := C.PrintLine(way)
RETURN status END main;
END Main.
```

It prints `cash`.

### Unknown fields

A `Message` keeps every field, also those that you do not know. `NextField` walks over them in the order in which they were sent, and
`PutFields` copies one, byte for byte. So a program can change one field and keep what a newer program has added:

```oberon
MODULE Main;
(* Count the logins in a message { uint32 logins = 1; ... } of which only field 1 is known here. *)
IMPORT P := Protobuf, C := IO.Console, Text;

PROCEDURE CountLogin(old: BYTES; VAR new: BYTES): INTEGER;
VAR m, field: P.Message; b: P.Builder; logins, at, number, status: INTEGER;
BEGIN
  status := P.Parse(old, m, at);
  IF status = P.Ok THEN status := P.GetUInt32(m, 1, logins) END;
  IF status = P.Ok THEN
    P.PutUInt32(b, 1, logins + 1); at := 0;
    WHILE P.NextField(m, at, number, field) DO IF number # 1 THEN P.PutFields(b, field) END END;
    status := P.Finish(b, new)
  END
RETURN status
END CountLogin;

PROCEDURE main(): INTEGER;
VAR b: P.Builder; data: BYTES; m: P.Message; text: STRING; logins, at, status, ignored: INTEGER;
BEGIN
  P.PutUInt32(b, 1, 6); P.PutString(b, 1000, "from a newer program"); status := P.Finish(b, data);
  IF status = P.Ok THEN status := CountLogin(data, data) END;
  IF status = P.Ok THEN status := P.Parse(data, m, at) END;
  IF status = P.Ok THEN status := P.GetUInt32(m, 1, logins) END;
  IF status = P.Ok THEN status := P.GetString(m, 1000, text) END;
  IF status = P.Ok THEN ignored := C.PrintLine(Text.FromInt(logins) + ", " + text) ELSE ignored := C.PrintLine(P.Describe(status)) END
RETURN status END main;
END Main.
```

It prints `7, from a newer program`.

`WireType(m, n)` tells how a field was sent: `Varint`, `Fixed32`, `Fixed64`, `Length` or `Group`, or -1 if it is absent. Groups are an old form
of nested messages. They are checked, walked over and copied, but the `Get` calls do not read them. `Protobuf.Reader` does. `Encoded(m)` gives
the bytes of a message.

### Many messages in one file

Protobuf messages do not say where they end. Many programs write the length in front of each, as a varint:

```oberon
MODULE Main;
IMPORT P := Protobuf, C := IO.Console, Text;

PROCEDURE main(): INTEGER;
VAR b: P.Builder; one, all: BYTES; m: P.Message; i, x, at, errorAt, status, ignored: INTEGER;
BEGIN
  FOR i := 1 TO 3 DO
    P.PutInt32(b, 1, 10 * i); status := P.Finish(b, one);
    IF status = P.Ok THEN all := all + P.Delimited(one) END
  END;

  at := 0; status := P.Next(all, at, m, errorAt);
  WHILE status = P.Ok DO
    status := P.GetInt32(m, 1, x);
    IF status = P.Ok THEN ignored := C.PrintLine(Text.FromInt(x)); status := P.Next(all, at, m, errorAt) END
  END;
  IF status = P.Done THEN status := P.Ok ELSE ignored := C.PrintLine(P.Describe(status)) END
RETURN status END main;
END Main.
```

It prints 10, 20 and 30. `Next` reads the message at offset `at` and moves `at` behind it. `Done` means the end. After any other status than
`Ok` it leaves `at`, so after `Truncated` you can keep the bytes from there and add more. `errorAt` counts from the start of the data.

## Limits

| Limit, for each message | `Defaults` | Largest |
|---|---|---|
| `depth`: messages and groups inside each other | 100 | 256, `MaxDepth` |
| `size`: bytes | 16777216 | 2147483647, `MaxSize` |

`Parse` and `Next` use the defaults. For your own, call `Defaults(limits)`, change what you need, and take `ParseWithin` or `NextWithin`. 0 allows
none. A length that is beyond the limit is refused before the contents arrive. The messages inside a message share its depth, so a program that
follows them comes to an end at the limit, with `TooDeep`. A list of numbers can take several times the memory of the packed field that it
comes from.

A `Builder` opens up to `MaxDepth` messages inside each other with `BeginMessage`, more than the defaults let in again. `PutMessage`, `PutFields` and
`PutBytes` do not count what is nested in what they put. So a message can become deeper than this library reads, also with `MaxDepth`: `Finish`
gives `Ok`, and reading it stops with `TooDeep`. [LIMITS.md](LIMITS.md) has the reason for every fixed number.

## Every status

`Describe(status)` gives a sentence for each. The numbers are the same in all three modules.

| Status | From | Meaning |
|---|---|---|
| `Ok` | all | It worked. |
| `Done` | `Next` | There is no further message. This is no failure. |
| `Truncated` | `Parse`, `Next`, `Reader` | The data ends too early. |
| `Corrupt` | `Parse`, `Next`, `Get`, `Reader` | This is not a message: a number of more than ten bytes or 64 bits, a field number outside 1 .. 536870911, a wire type that does not exist, groups that do not match, a length of 2 GiB or more, or a field that is longer than the message around it. From a `Get` call for a list also: a packed field that ends inside a number. |
| `TooDeep` | `Parse`, `Next`, `Get`, `Finish`, `Reader`, `Writer` | More messages inside each other than allowed. |
| `TooLarge` | `Parse`, `Next`, `Finish`, `Reader`, `Writer` | More bytes than allowed, or a field announces more. |
| `Missing` | `GetMessage`, `GetEntry` | There is no such message or entry. |
| `WrongType` | `Get`, `As` | The field is there, but was sent as another type. |
| `Overflow` | `Get...AsInt`, `Finish`, `Writer` | The variable, or the type of the field, cannot hold the number. |
| `InvalidUTF8` | `GetString`, `GetStrings`, `Writer` | A string is not UTF-8. |
| `InvalidRange` | all | A field number, a limit, an offset or a range is outside its bounds. This is a mistake in the program. |
| `InvalidState` | `Finish`, `Reader`, `Writer` | The calls do not fit together, such as `BeginMessage` without `EndMessage`. |
| `NeedInput` | `Reader` | Offer more input, or call `Finish`. |
| `NoSpace` | `Writer` | Your array is too small. |

## Without a heap, or in pieces

`Protobuf.Reader` and `Protobuf.Writer` work on arrays that you own. They allocate nothing, keep no reference to the arrays, and compile with
`--heap none`. This program writes two messages, each with its length in front, and reads them back byte by byte:

```oberon
MODULE Main;
(* Write two messages into a small array, each with its length in front, and add up numbers of messages
   that arrive in pieces. Neither needs a heap. In .proto terms:

     message Point { sint32 x = 1; sint32 y = 2; }
     message Line  { repeated Point points = 1; repeated uint32 widths = 2; } *)
IMPORT R := Protobuf.Reader, W := Protobuf.Writer, Bytes;

CONST Points = 1; Widths = 2; X = 1; Y = 2;

TYPE Sums = RECORD x, widths, lines: INTEGER END;

PROCEDURE WritePoint(VAR w: W.Writer; VAR dst: ARRAY OF BYTE; VAR used: INTEGER; x, y: INTEGER): INTEGER;
VAR status: INTEGER;
BEGIN
  status := W.Begin(w, dst, used, Points);
  IF status = W.Ok THEN status := W.WriteSInt32(dst, used, X, x) END;
  IF status = W.Ok THEN status := W.WriteSInt32(dst, used, Y, y) END;
  IF status = W.Ok THEN status := W.End(w, dst, used) END
RETURN status
END WritePoint;

(* Use the events in the bytes of piece. The reader remembers where the last piece ended. *)
PROCEDURE Take(VAR r: R.Reader; piece: ARRAY OF BYTE; count: INTEGER; VAR sums: Sums): INTEGER;
VAR input: Bytes.Range; e: R.Event; status, n: INTEGER;
BEGIN
  input.start := 0; input.count := count;
  status := R.Next(r, piece, input, e);
  WHILE status = R.Ok DO
    IF e.kind = R.Length THEN
      IF e.number = Points THEN status := R.Enter(r)
      ELSIF e.number = Widths THEN status := R.EnterPacked(r, R.Varint)
      END
    ELSIF e.kind = R.EndMessage THEN IF e.number = 0 THEN INC(sums.lines) END
    ELSIF (e.depth = 1) & (e.number = X) THEN status := R.AsSInt32(e, n); INC(sums.x, n)
    ELSIF (e.depth = 0) & (e.number = Widths) & (e.kind = R.Varint) THEN
      status := R.AsUInt32(e, n); INC(sums.widths, n)
    END;
    IF status = R.Ok THEN status := R.Next(r, piece, input, e) END
  END
RETURN status      (* NeedInput, unless the input is damaged *)
END Take;

PROCEDURE main(): INTEGER;
VAR w: W.Writer; r: R.Reader; limits: R.Limits; wire: ARRAY 64 OF BYTE; one: ARRAY 1 OF BYTE; used, i: INTEGER; sums: Sums;
BEGIN
  ASSERT(W.BeginDelimited(w, wire, used) = W.Ok);
    ASSERT(WritePoint(w, wire, used, 100, -5) = W.Ok);
    ASSERT(WritePoint(w, wire, used, -1, 7) = W.Ok);
    ASSERT(W.Begin(w, wire, used, Widths) = W.Ok);
      ASSERT(W.AddUInt32(wire, used, 300) = W.Ok);
      ASSERT(W.AddUInt32(wire, used, 2) = W.Ok);
    ASSERT(W.End(w, wire, used) = W.Ok);
  ASSERT(W.End(w, wire, used) = W.Ok);
  ASSERT(W.BeginDelimited(w, wire, used) = W.Ok);
    ASSERT(WritePoint(w, wire, used, 1, 1) = W.Ok);
  ASSERT(W.End(w, wire, used) = W.Ok);
  ASSERT(W.Finish(w) = W.Ok);

  R.Defaults(limits); ASSERT(R.ResetDelimited(r, limits) = R.Ok);
  FOR i := 0 TO used - 1 DO
    one[0] := wire[i]; ASSERT(Take(r, one, 1, sums) = R.NeedInput)
  END;
  ASSERT(R.Finish(r) = R.Ok); ASSERT((sums.x = 100) & (sums.widths = 302) & (sums.lines = 2))
RETURN 0 END main;
END Main.
```

It prints nothing; its exit status is 0.

### Reader

A new `Reader` has the default limits. `Reset(r, limits)` starts afresh with your own, and `ResetDelimited(r, limits)` does so for messages with
their length in front. `Next(r, src, input, event)` reads from `input`, a range of your array, and moves it forward. The input may be cut
anywhere.

| Status of `Next` | What to do |
|---|---|
| `Ok` | Use `event`, and call again. |
| `NeedInput` | `input` is used up. Offer the bytes that follow, or call `Finish(r)` if there are none. It gives `Truncated` if the input was cut. |
| `InvalidRange` | `input` lies outside `src`. Nothing has changed. |
| any other | The input is refused. `ErrorAt(r)` is the offset, counted over all input. Every call gives the same status until `Reset`. |

| `event.kind` | What it is |
|---|---|
| `Varint`, `Fixed32`, `Fixed64` | A number. `AsInt32(event, x)` and the like give its value; there is one for each type. |
| `Length` | The head of a field with `size` bytes of contents. Choose what they are, as below. |
| `Data` | Some bytes of the contents: `part` is where they are in `src`, `before` counts the earlier ones, `last` marks the final piece. |
| `EndMessage`, `EndPacked` | The end of what `Enter` or `EnterPacked` began, or of a message with its length in front. |
| `StartGroup`, `EndGroup` | Around the fields of a group. |
| `StartMessage` | A message with its length in front begins. |

After `Length` call one of these, or none:

- `Enter(r)` reads the contents as a message.
- `EnterPacked(r, kind)` reads them as numbers. `kind` is `Varint`, `Fixed32` or `Fixed64`.
- `Jump(r)` passes over them, for input that can seek. Go on with the byte at `Offset(r)`. **If your input ends before that offset, it was cut**;
  the reader cannot see that.
- With none of them, `Data` events follow. The reader does not check that strings are UTF-8.

`number` is the field number and `depth` counts the messages and groups around the field. Look at both: field 1 of an inner message is not
field 1 of the outer one.

### Writer

Each call appends one whole field to `dst` from `used` on and moves `used`, or changes nothing.

| Call | Appends |
|---|---|
| `WriteInt32(dst, used, number, x)` | A field with a number. There is one for each type. |
| `WriteString(dst, used, number, src, part)`, `WriteBytes` | A field with the bytes `part` of `src`. `src` may be `dst`. |
| `WriteHead(dst, used, number, size)` | Only the head. Append `size` bytes yourself. |
| `Begin(w, dst, used, number)`, `End(w, dst, used)` | A nested message with the fields between the two, or a packed field with `AddInt32(dst, used, x)` and the like. |
| `BeginDelimited(w, dst, used)`, `End` | A message with its length in front. |

`End` puts the length in front of the contents when it is known, so all of them have to fit in `dst`. `Finish(w)` gives `InvalidState` if
something has not ended, and `Reset(w)` forgets it.

## Not supported

- `.proto` files and generated code, the JSON form, and gRPC.
- Checking a message against its `.proto` file: which fields there are, `required`, the values of an enum.
- Groups in the `Get` calls, also as "delimited" fields of protobuf editions. `Protobuf.Reader` reads them.
- The types of `google.protobuf`, such as `Timestamp` and `Any`, have no calls of their own. They are messages like any other. Extensions are
  fields like any other.
- Field numbers 19000 to 19999, which protobuf keeps for itself, are not refused.
- Protobuf forgets a message in a `oneof` when another member follows. `GetMessage` still merges the parts from before.

## What was checked

Tested on macOS arm64 with Oberon 1.2.0 and 1.4.0, with and without optimization, and the two modules for streaming with `--heap none`.

We compared it with `protoc` 37.1, Google's own program, on 5,151 inputs: messages of every type, valid, cut, damaged and random. `protoc` read what
the library had written with the same values, and the library read what `protoc` had written. Three things differ, and all three are described
above: a known field with an unfitting wire type, tags and lengths longer than five bytes, and surplus bits at the end of
a number. Not compared were the payloads of NaN, closed enums of proto2 and messages near 2 GiB. The comparison is not part of the tests.

Also, `tests/differential` holds a second codec, written from the encoding guide, that shares nothing with the library. Two examples of the
guide are among the tests.
That codec made 1,385 cases for the reader and 1,128 for whole messages: every type with numbers at its boundaries, tags, lengths and numbers
in every length up to ten bytes, groups, messages at the depth limit, and random messages, whole and damaged. It also compares the two
on more random messages, also cut and damaged ones.

## Running the tests

```sh
git clone https://github.com/frogfishio/oberon-protobuf.git
cd oberon-protobuf
gritpack sync
oberon run --release --member tests/core
oberon run --release --member tests/values
oberon run --release --member tests/differential
```

Exit status 0 means that every check passed. `core` and `values` print nothing, and stop at the first check that fails. `differential` prints how
many messages it read with which status. `oberon run --release --member tests/differential -- core` writes the cases of `tests/core` again.

## Licence

MIT, see [LICENSE](LICENSE).
