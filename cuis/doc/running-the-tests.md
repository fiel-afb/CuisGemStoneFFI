# Running the tests

They need a live stone. Write a configuration file (see the class comment of `GemStoneFFITestCase`):

```
gsVersion=3.7.6
host=gemstone.example.com
netldi=50377
stone=gs64stone
userName=DataCurator
passwordFile=/home/me/.gemstone-password
libraryDirectory=/opt/gemstone/clientlibs
timeout=30
allowCommit=false
```

```smalltalk
GemStoneFFITestCase configFile: '/path/to/gemstoneffi-test.conf'.
GsSessionTest buildSuite run.
```

By default the tests run in the semantics of PharoGemStoneFFI (flags off);
the tests of one semantics (blocking by default, a deadline) set their flags themselves.

Each test that logs in is checked for leaks: every session the test logged in with `loggedInSession`
must end with nothing to commit (`System needsCommit` false), the stone's session numbers that appeared
during the test must be gone within 30 s of its end, and `GsSession`'s registry must not keep any of the
test's sessions.

## Running the tests against a shared stone

The rule: **a test never persists anything in a stone that others use.** By default (`allowCommit`
absent or `false`) the suite commits nothing. A test that would persist something (`skipUnlessCommitAllowed`) is
**skipped** unless the configuration has `allowCommit=true` (or `GemStoneFFITestCase allowCommit: true`
after reading it). Set it only on a stone of your own.

Cuis' SUnit has no skip: a skipped test ends at once and SUnit counts it as passed; it is recorded in
`GemStoneFFITestCase skipped` (test -> reason), so a runner should subtract those from the passes and
report them as skipped (`GemStoneFFITestCase resetSkipped` before a run).

The leak check counts every session that appears in the stone during a test, whoever made it, so run the
suite when no other client logs in or out of that stone: another client's session that appears during a test
fails it. A failure names each session left with its gem pid and client address, so that it can be told from
a leak of the test.

Besides that, the tests change nothing outside `SessionTemps` and the shared counter 1
(`GsSessionTest>>testForkAndDetach`, as in PharoGemStoneFFI; shared counters are not persistent).
