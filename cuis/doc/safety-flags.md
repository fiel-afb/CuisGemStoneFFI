# Safety flags

Off by default: the core behaves like PharoGemStoneFFI.

The core behaves like PharoGemStoneFFI: `executeString:` and `executeStringAndFetchResultString:` call the
blocking GCI functions PharoGemStoneFFI calls (`GciTsExecute_`, `GciTsExecuteFetchBytes`), the login is
the blocking `GciTsLogin`, and nothing has a deadline. A blocking GCI call stops the whole Cuis VM until the
gem answers. Three flags of `GciThreadSafeInterface` (and so of `GsSession`, which passes them on) change
that; all three are off by default:

- `nonBlocking: true` - `executeString:`, `executeStringAndFetchResultString:` and the other
  `executeStringAndFetchResult...` run as `GciTsNbExecute` and wait in Smalltalk `Delay`s (the VM keeps
  running other processes). `GciTsExecuteFetchBytes` has no non-blocking variant, so the source runs with
  `GciTsNbExecute` and its bytes are then fetched by `GciTsExecuteFetchBytes` of `self` in the context of
  the result (no code of the caller runs in that second call; it makes the same checks and errors). On Unix
  the login is `GciTsNbLogin`.
- `probeNetldi: true` - before a blocking `GciTsLogin` (Windows, which has no `GciTsNbLogin`; Unix without
  `nonBlocking`) the NetLDI of the gem NRS is probed over TCP within the deadline, so a wrong or dead host
  fails at once instead of freezing the VM. If that NetLDI accepts the connection and then does not answer,
  `GciTsLogin` still blocks until the library gives up (21 to 44 s were seen).
- `timeout: seconds` - the deadline of every wait done in Smalltalk: the non-blocking executions, the
  result of `executeStringNb:` (`blockAndFetchNbResult`), and the login when `nonBlocking` or `probeNetldi`
  (60 s when `timeout` is nil). When a call passes it, the gem gets a soft break (`GciTsBreak`, GemStone
  error 6003) and the session stays usable; if the gem does not answer 5 s later, the session is dropped
  (`GciTsNbLogout`). A timeout does not apply to a blocking execution.

Whatever the flags: the waits of the non-blocking protocol (`getNbCallStatusWithMaxDelay:`,
`blockAndFetchNbResult`) poll with a 0 timeout and wait in `Delay`s (PharoGemStoneFFI passes the delay to
`GciTsNbPoll`, which blocks the VM; the answers are the same), and `logout` blocks (`GciTsLogout`).

A session takes one Smalltalk process at a time: two processes calling the same session at once, without a
`timeout`, hang forever. Give each process its own `GsSession`, or set `timeout:`.
