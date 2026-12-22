# Differences from PharoGemStoneFFI

What the Cuis port changed in GemTalk's classes, and why. The code says the same in each adapted method, in a comment line that starts with `Cuis:`, and the fork of PharoGemStoneFFI (branch `cuis`, commit `a95e356`) has one commit per change, with the reason in its message: `git diff main..cuis` is the whole port.

Forced by Cuis:

- **FFI.** PharoGemStoneFFI uses Pharo's UFFI (`ffiCall: #( ... ) library: self gsLibraryPath`). The Cuis
  FFI declares a callout with a `<cdecl: ...>` pragma, and a callout with no module runs against the
  library its receiver names. So `GciInterface` is a subclass of `ExternalLibrary`, and each interface is
  the library at its `gsLibraryPath`. The selectors of the callouts are those of PharoGemStoneFFI; each
  comment gives the C prototype.
- **Types.** The Cuis FFI reads the types of a pragma when the method is compiled, so the GCI typedefs
  cannot come from the pool `GciTypes`. The pragmas say `uint64` for `OopType` and `int32` for
  `BoolType`, and every pointer is `void*`. `GciTypes` is a `SharedPool` that holds the same names, for
  reference.
- **Arguments.** Because every pointer is `void*`, the callers pass `gsError getHandle` everywhere
  (PharoGemStoneFFI passes the structure itself in some places).
- **Structures.** `GciErrSType` and `GciTsObjInfo` are `ExternalStructure`s. Their members are described
  in `fieldsDesc`, as in PharoGemStoneFFI (as `(type name)` pairs; `OopType`, `OopTypeArray10` and
  `CharArray1025` come from the pool `GciTypes`). UFFI computes the offsets from that description; the
  Cuis structure compiler lays members end to end without aligning them, so `GciStructLayout` does it:
  each member aligned to its size (1, 2, 4, 8; an array to its element), the structure to its most aligned
  member, and a final pad (the rules of System V x86-64 and of Microsoft x64, which agree for these types).
  `fields` is the Cuis spec it writes, with the padding spelled out, and the `OFFSET_` class variables are
  the computed offsets. Bitfields, unions and nested structures are refused, not approximated (the 3.7.6
  structures have none: `_bits` of `GciTsObjInfo` is an `unsigned short` read with masks). `GciErrSType
  externalNew` answers zeroed memory. `args` answers an `Array` of 10 OOPs.
- **Re-binding.** Pharo resets its callouts (`resetFfiMethods`) when another library version is used.
  The Cuis port makes the function addresses cached in the callouts' `ExternalLibraryFunction`s null,
  which has the same effect. Only one version (3.7.6) was tried.
- **C strings.** The Cuis FFI has no `FFIExternalArray`, so `GsExternalByteString` is an
  `ExternalObject` on memory from `ExternalAddress allocate:`, with the same protocol (`new:`,
  `newWithNull:`, `newFromByteString:`, `at:`, `at:put:`, `size`, `sizeNoNull`, `asByteString`,
  `asByteArrayOfSize:`, `asByteStringOfSize:`, `free`). `GsExternalByteString null` stands for
  `FFIExternalObject null`. Cuis has no `ByteString`: those methods answer a `String`.
- **System.** No `SessionManager` (Cuis: `Smalltalk addToStartUpList:`); no `FileDialogWindow` (when
  the library directory is not set, an error says how to set it); the environment (`GEMSTONE_LIB_DIR`,
  `PATH`) is read only through OSProcess, when it is loaded. `addLibraryPathToSystemPath:` (Windows only,
  as upstream) changes `PATH` only if OSProcess's process accessor can write the environment; the Windows
  accessor of OSProcess cannot, so on Windows it does nothing, with or without OSProcess. Nothing is lost:
  the Cuis VM loads the library by its full path, and with the 3.7.6 client libraries Windows finds
  `libssl` and the `vcruntime` DLLs in the same folder.
- **Tests.** Cuis refuses lowercase class variable names, so `GemStoneFFITestCase` has `GsVersion`,
  `Host`, `Netldi` and `Stone` (same accessors). Cuis' `TestCase` has no `assert:identicalTo:` (added to
  `GemStoneFFITestCase`) and no `timeLimit:` (left out). The test package is `Tests-GemStoneFFI`
  (see the README).

Chosen for the Cuis port (`cuis extensions` and adapted methods):

- **The client library is checked before use, as far as it can be.** `GciThreadSafeInterface
  newForGsVersion:` asks the library its version (`GciTsVersion`): it must be the one asked for. Then
  `checkStructLayoutsForVersion:` checks two things. (1) The version is in the range whose headers were
  read: its major.minor is in `GciThreadSafeInterface class>>knownStructSizes` (3.7 -> `GciErrSType` 2168,
  `GciTsObjInfo` 40, read from `gci.ht`/`gcits.ht` of 3.7.6) and it is not older than
  `GsSession minGsVersionString` (3.7.1). Every 3.7.x from 3.7.1 on is accepted on the assumption that
  so far GemTalk has changed these structures only between major versions (observed, not promised). (2) The layouts computed from
  `fieldsDesc` have the sizes written in that table: both are in the image, so this is internal
  consistency (it catches a `fieldsDesc` edited by mistake), not a measure of the library. Otherwise
  `GsLayoutError` (a `GsVersionError` whose fault is this package's table, `isClient` nil), with the
  versions and sizes in its text, before any session exists. **Not
  detectable:** the library has no `sizeof()` at run time (`gcits.hf` exports none, and `GciErrSType` has
  no size field), so a library whose structures differ from those headers while its version is in the
  range would be read with wrong offsets. A new major.minor is added to the table only after reading its
  headers. (PharoGemStoneFFI raises `GsVersionError` only after the login, for versions before 3.7.1; that
  check is kept.)
- **Safety flags**, off by default (see `cuis/doc/safety-flags.md`): non-blocking executions, deadlines, a probe of
  the NetLDI before a blocking login. With them off, `executeString:`, `executeStringAndFetchResult...` and
  the login make the GCI calls PharoGemStoneFFI makes. The waits of `getNbCallStatusWithMaxDelay:` and
  `blockAndFetchNbResult` are Smalltalk `Delay`s in any case.
- **Callouts are checked against C.** `GciCalloutSignatureTest` reads the C prototype in the comment of
  each callout and compares it with what its pragma compiled to (symbol, return type, number and order of
  the arguments). The prototypes of PharoGemStoneFFI's `ffiCall:`s are kept, except `GciTsExecute_`, which
  Pharo declares `int64` and `gcits.hf` `OopType` (the pragma says `uint64`).
- **Errors leave nothing behind.** PharoGemStoneFFI leaves the GsProcess of a runtime error suspended in
  the gem, with its OOPs in the export set. The Cuis port discards it (`GciTsClearStack`) and releases
  them before the `GciError` is signaled (except the OOPs the program still holds, as a raw OOP or a
  forwarder: those stay, so an error never takes an object from under them), unless `keepErrorContext: true`
  (then the process stays in the gem, for an extension package to keep). `GciError` is a
  value, as upstream: it also keeps `context`, `exceptionObj`, `category` and `arguments` as plain Integers
  (no hold in the export set, no way to act on the gem) and answers `isFatal`, `isCompileError`,
  `isSoftBreak` and `hasContext`. A failure on the client side (a deadline, an unreachable NetLDI, a bad
  argument) is a `GciError` whose `number` is nil.
- **Error texts** are decoded as UTF-8; a text cut at 1024 bytes in the middle of a character loses that
  character instead of ending in a stray byte.
- **NUL.** A string with a NUL is refused as a C string (source code, password, NRS): PharoGemStoneFFI
  would cut it there.
- **Passwords.** `GsExternalByteString>>free` writes zeros over the memory the image wrote into (a
  password, an NRS, source code) before freeing it; result buffers, which only C wrote into, are freed
  without the wipe.
- **Sessions.** `GsSession`'s registry is weak (a `WeakIdentitySet`; PharoGemStoneFFI: `IdentitySet`). A
  session the program drops without a logout is garbage collected, and the finalization of its
  `GciThreadSafeInterface` (the Cuis `FinalizationRegistry`) logs it out with `GciTsNbLogout` from a
  background process. The executor is a `GsSessionGuard`: it holds only the `GciSession` handle and the
  library path and knows only `GciTsNbLogout`; it is not an interface (it cannot execute, and it is not
  counted among the logged-in interfaces). Forwarders and errors of the session reach its interface and keep
  it logged in while they live. `GsSession logoutAll` logs out every session still in the registry and every
  interface still logged in that the registry no longer reaches (one that only a forwarder holds:
  `GciThreadSafeInterface class>>loggedInInterfaces`, a weak registry). What the guard logged out on its own is
  not silent: `GsSession droppedSessions` (the last 100, with when and why) and `droppedSessionCount`.
- **A non-blocking call is marked from start to end.** `executeStringNb:` marks the call in progress until
  `blockAndFetchNbResult` fetches its result (or the session is gone), so that no background process
  makes a GCI call on the session meanwhile.
  (`GciTsCallInProgress` does not tell: it answers 0 while a non-blocking call is in progress.)
- **Extension state.** A Cuis package cannot add instance variables to a class of another package.
  `GciThreadSafeInterface` has one instance variable, `properties`, where an extension package can keep its
  state. `GciError` has none: it is a value.

Bugs of PharoGemStoneFFI fixed in the port:

- `GsSession class>>newForGsVersion:threadSafe:` answered the class (the `^` was missing).
- `GciInterface class>>oopToSmallInt:` and `SmallInteger>>asGemStoneOop` were wrong for negative
  numbers (an `OopType` is unsigned).
- `GemStoneFFITestCase class>>isAbstract` compared the class name with the class, so it was never true.
- `GsSessionTest>>testLoginWithSpaces` assigned the class variable `host` by mistake.

Adapted in the ported tests: the user and password come from the configuration (PharoGemStoneFFI uses
the literals `DataCurator`/`swordfish`), and the sessions do not keep their gem logs, so the tests leave
no files on the stone's host.
