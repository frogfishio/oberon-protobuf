# Limits

What a user can set is in the README under "Limits". This page gives the reason for each number that stands in the code.

## fixed-by-the-standard
- Value: 2, 3, 4, 5, 6, 7, 8, 9, 10, 20, 23, 29, 31, 32, 52, 63, 64, 127, 128, 255, 256, 873, 896, 897, 2047, 8388608, 536870911, 536870912,
  2139095040, 2147483647, 2147483648, 4294967296, 4503599627370496, 9223372036854775807
- Why: the protobuf encoding, the size of a byte and of an INTEGER, and the layout of binary32 and binary64 fix them: a varint has at most ten
  bytes of seven bits, a tag has a wire type of three bits and a field number up to 536870911, a message has less than 2 GiB. A
  buffer of 20 bytes holds the longest tag and the longest number. With any other number the result is wrong.
- At the limit: input beyond them is `Corrupt`. In a Builder or a Writer, such a field number is `InvalidRange` and such a size is `TooLarge`.
  No test makes `Finish` give `TooLarge`: it would need a message of 2 GiB.

## defaults
- Value: 100, 16777216
- Why: `Defaults` protects a program that reads input from strangers. Without `size` one message could take all the memory. `depth` protects a
  program that calls itself for each nested message, and 100 is also the default of the C++ and Java implementations. You
  can set both, up to `MaxDepth` and `MaxSize`.
- At the limit: `Parse`, `Next` and the reader give `TooDeep` or `TooLarge`, and the offset of the field.

## deepest-nesting
- Value: 256
- Why: a Reader and a Writer work without a heap, so what they remember of each open message is in an array of fixed length inside them. A longer one
  would make every Reader larger, also for messages that are three levels deep, and many receivers refuse more than 100. The
  Builder has the same limit for `BeginMessage`. `PutMessage`, `PutFields` and `PutBytes` do not count what is nested in the bytes that they put, so with
  them a Builder can make a message that is deeper than this library reads.
- At the limit: `Reset`, `ParseWithin` and `NextWithin` refuse a larger `depth` with `InvalidRange`. A 257th `BeginMessage` or `Begin` inside each other
  gives `TooDeep`. So does reading, at the message that is too deep.

## blocks-for-copying
- Value: 8, 32, 256, 512, 4096
- Why: bytes are gathered in an array and added to a value of type BYTES a block at a time, because adding them one by one copies the value each time.
  Reading begins with 32 bytes and doubles up to 256, so that a tiny message does not copy a whole block. Each element of a list takes 8 bytes.
- At the limit: nothing happens. The block is handed over and the next one begins.
