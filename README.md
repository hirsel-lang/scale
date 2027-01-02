# hirsel.ai/scale

SCALE wire codecs, a portable type registry and an offline source generator in
one Hirsel package. The only dependency is the toolchain standard library.
All three modules take ordinary values and require no grants.

## Wire values

Bind the library to `scale`. Pass a codec body to `decode`, `decode_prefix`,
`size` or `encode`. For example, a compact value can be followed by another
message.

```hirsel
pub fn example() -> Result[(), scale.Error] {
    let cap = scale.Limits(bytes_max: 2, items: 1, depth: 1)
    let (value, used) = scale.decode_prefix([1, 1, 99], cap, scale.compact)?
    assert(value == 64 && used == 2)
    assert(scale.decode([1, 1, 99], cap, scale.compact) == Error(Trailing(2)))
    assert(scale.encode(value, cap, scale.put_compact) == Ok([1, 1]))
    Ok(())
}
```

The byte budget covers consumed or produced bytes. The root costs one item
at depth one. Use `read` and `write` for each child of a custom product or
variant. The combinators `optional`, `outcome`, `pair`, `array` and `sequence`
do this themselves. Tags and lengths belong to the enclosing item. A blob,
text string or packed bit sequence is one value. A sequence of elements
charges each element, including every zero-byte unit. After checking the
count, the decoder may reserve space for all entries or half the entries
rounded up. The reservation must fit within twice the remaining input
budget. The list grows on demand beyond that reservation. Discard a
reader after an error. Keep recursive static codecs within a sensible
stack depth.

- `integer` and `put_integer` use the selected signed or unsigned width in
  little-endian order. The four wide records expose 16 or 32 exact bytes in
  `le`, with signed values in two's complement.
- `compact` accepts canonical values through u64. `count` restricts them to
  u32. `compact_u128` and `put_compact_u128` cover Compact<u128> with a `U128`
  and need no list for it. `compact_bytes` and `put_compact_bytes` take a
  width from 1 through 67 and use a zero-extended little-endian magnitude of
  exactly that width.
- `option_bool` is Parity's one-byte OptionBool. The tags 0, 1 and 2 mean
  absent, true and false. Ordinary `optional(mut r, scale.boolean)` consumes
  a presence tag and a separate Boolean when present.
- `bits` preserves packed store words and their padding. Pass the store
  width in bytes and the bit order to `bit` to project a single bit.

## Portable metadata

Use `scale_info.decode` for a SCALE PortableRegistry or `decode_prefix` to
read one at the start of a larger message. The caller handles any surrounding
envelope. `types` borrows the validated table. `validate` also accepts an
owned list of nodes built by a caller.

IDs must match table positions. Validation checks references, variant indices
and cycles of mandatory fields. Sequence lengths and variant tags allow
recursive descent. Zero-length arrays never visit their element. A compact
target is an unsigned primitive, or a record or tuple whose only field is one,
at any depth. `compact_width` gives its width in bytes. Other compact targets,
including the unit type, are refused. Bit stores are unsigned primitives
through u64. Bit order is a unit composite whose path ends in `Lsb0` or
`Msb0`, resolved by `bit_order`.

`scale_info.walk` validates exactly one value and reports each completed
field before its parent. The callback receives the encoded slice and an
event with the type ID, sibling ordinal, depth, half-open byte range and
optional discriminant. It can decode selected slices with the wire module.
The explicit traversal stack grows with depth. Events may precede a later
error. `inspect` returns `Complete(consumed)` for a prefix or `Stopped(offset)`
when the callback returns false. Stopping leaves the rest unchecked.

## Offline generation

Call `scale_gen.generate` on a validated registry, or `scale_gen.from_bytes`
on the complete registry bytes. The result is a source string. Add it as a
module in a package with the library bound to `scale`. Names use numeric
IDs, field ordinals and wire tags so metadata strings never enter source.
For type 5 in the example, use `scale.decode(data, cap, generated.read_5)`
and `scale.encode(value, cap, generated.write_5)`. The emitted code also
works with `scale.size` and `scale.decode_prefix`. Variant payloads use
boxes for recursion. Fixed arrays check their declared length on write.

The example registry and pure generator entry are in [schema.hirsel](tests/schema.hirsel).
The `generator_reproduces_fixture` law in [fixture.hirsel](tests/fixture.hirsel)
runs that entry and compares its output with [the compiled fixture](tests/generated.hirsel),
ignoring the whitespace and trailing commas that `hirsel fmt` owns.

```sh
hirsel fmt --check .
hirsel check . --frozen
hirsel test . --all --frozen --grant ReadOnlyDir=tests --fixture tests=tests -j 2 --rerun
```

The wire fixtures follow [parity-scale-codec](https://github.com/paritytech/parity-scale-codec/tree/317a8327c4df489ff97d6a2a90a360c657478468)
and the registry layout follows [scale-info](https://github.com/paritytech/scale-info/tree/7629a7fa4023674f015aa47730a65367cf56d2b7).
The fixtures use synthetic data. They exercise byte-level rules and do not
establish interoperability with a live peer. [NOTICES.md](NOTICES.md) lists the
ported upstream cases and those left out.
