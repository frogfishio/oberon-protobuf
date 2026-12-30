# Protocol Buffers: what remains

- [ ] Run the conformance suite of protobuf. So far, version 1.0.0 was compared with `protoc` by hand; the README says how.
- [ ] Test that `Finish` gives `TooLarge`. It needs a message of 2 GiB, so it was read but never run.
- [ ] Decide whether `GetMessage` should read groups. Protobuf editions use them again as "delimited" fields.
- [ ] Performance. Every Get call reads the message from the start. An index made by `Parse` would help messages with many fields.

## A generator, sketched

`protoc` can hand a plugin the parsed `.proto` files as a protobuf message (`CodeGeneratorRequest`). This library can read
that message, so the generator can be an Oberon program without a parser of its own. For

```proto
message Order { uint32 id = 1; string customer = 2; optional string note = 3; repeated Line lines = 4;
                repeated sint32 ratings = 5; Status status = 6; oneof pay { string card = 7; bool cash = 8; } }
```

the client would see one plain record for each message, and two calls:

```oberon
CONST StatusOpen* = 0; StatusPaid* = 1;
      PayNone* = 0; PayCard* = 7; PayCash* = 8;
TYPE Order* = RECORD
       id*: INTEGER; customer*: STRING;
       hasNote*: BOOLEAN; note*: STRING;          (* optional: presence is its own field *)
       lines*: P.Messages;                        (* read one with LineAt(order.lines, i, line) *)
       ratings*: P.Ints;
       status*: INTEGER;                          (* open: may be a number without a name *)
       pay*: INTEGER; card*: STRING; cash*: BOOLEAN;
       unknown: P.Message                         (* kept, and written again *)
     END;
PROCEDURE DecodeOrder*(message: BYTES; VAR x: Order; VAR errorAt: INTEGER): INTEGER;
PROCEDURE EncodeOrder*(x: Order; VAR message: BYTES): INTEGER;
```

What building the library showed:

- [ ] A record variable starts with zeros and empty strings, which are the proto3 defaults. So decoding needs no code for absent fields.
- [ ] The generated code should make one pass with a CASE on the field number, not one Get call for each field.
- [ ] Lists of records are the hard part, because Oberon has no generic lists. `P.Messages` needs a way to append a message, and one
  typed `LineAt` and `AddLine` for each message type.
- [ ] Recursive message types cannot be records inside themselves. Such a field has to stay a `P.Message` that is decoded on request.
- [ ] `uint64` needs an option: `UINT64`, or `INTEGER` with `Overflow`.
- [ ] A oneof member of a message type must forget its earlier parts when another member follows.
- [ ] Refuse what is not supported, with the place in the `.proto` file, and never leave it out silently.
