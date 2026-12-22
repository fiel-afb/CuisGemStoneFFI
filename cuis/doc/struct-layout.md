# Struct layout

The GCI returns two C structs, `GciErrSType` (2168 bytes) and `GciTsObjInfo` (40 bytes). Reading them
means knowing the byte offset of every member. Pharo's UFFI computes the alignment itself; the Cuis struct
compiler (`ExternalStructure class>>compileFields:withAccessors:`) lays members end to end without
alignment, so a plain `fields` spec reads `number` from the wrong byte and returns a plausible, wrong error
code. `GciStructLayout` plays UFFI's part: it takes PharoGemStoneFFI's `fieldsDesc` and applies the x86-64
alignment rules (System V and Microsoft x64 agree for these types). It refuses bitfields, unions, nested
structs and `#pragma pack` instead of approximating, and `knownStructSizes` refuses a client library whose
major.minor it does not know.

Limits:
- It is a copy of the compiler's reasoning, not the compiler.
- A library that reports a known version but ships a different struct is **not** detectable.
- x86-64 only: on ARM64 or 32-bit it would compute wrongly rather than refuse.

The VM exposes `primitiveAlignmentOf:` (Eliot Miranda, 2024); `compileFields:withAccessors:` does not call
it yet. If it did, `GciStructLayout` could be deleted and `fieldsDesc` would work as in Pharo.
