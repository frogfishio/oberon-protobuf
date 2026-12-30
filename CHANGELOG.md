# Changelog

## 1.0.0

- The first version.
- `Protobuf`: build messages with a call for each field, check a message and read typed fields from it, keep unknown fields, and read many
  messages with their length in front.
- `Protobuf.Reader`: a message as events, from input in pieces, without a heap.
- `Protobuf.Writer`: fields into your own array, without a heap.
