# CuisGemStoneFFI

GemStone GCI access via the Cuis Smalltalk FFI. A port of GemTalk's [PharoGemStoneFFI](https://github.com/GemTalk/PharoGemStoneFFI).

## Disclosure

The author of this repository is not a programmer. The port, the tests and the documentation
were written by Claude (Anthropic's Claude Code) under his direction: he chose what to port, how faithful to
stay, what to leave out and what to keep as the original, but he did not read the code, and no human has read
every line of it. What stands in for that reading: every divergence from PharoGemStoneFFI is marked in the
code (`Cuis:`, `Fix`) and is a commit on branch `cuis` of this fork (https://github.com/fiel-afb/CuisGemStoneFFI;
`git diff main..cuis` shows them all, one commit per change with its reason); the two `.pck.st` files regenerate
from that branch with Tonel-Pck; 55 tests run against a live GemStone/S 64 Bit 3.7.6 stone; three independent reviews
by model instances that had not written the code rejected two versions (0.4.0, 0.4.1) and accepted 0.4.2 and
0.5.3.

Not reviewed or endorsed by GemTalk Systems. Use it with that in mind.

## Prerequisites

**GemStone version 3.7.1 or later is required** (as PharoGemStoneFFI 1.1). Tested against 3.7.6.

Tested on Cuis Smalltalk 7.8, 64-bit, Linux x86-64 and Windows 11 x64 (Windows: the tests that do not log in,
and the full suite of 0.5.0). Other Cuis versions or platforms will probably work but might not. macOS and
32-bit were not tried.

You must have the GemStone client libraries for 3.7.1 or later for the platform you're running on. They are
in GemTalk's `GemStoneClientLibs<version>-<platform>.zip`:
https://downloads.gemtalksystems.com/pub/GemStone64/3.7.6/

You must have a running GemStone stone and NetLDI that your machine can reach.

Cuis must have the `FFI` and `Network-Kernel` packages (they ship in `Packages/System`).

## Installation

### Client Library Installation

Choose a location for the client library files and unzip the zip file there. It unzips into
`<version>/64bit/`:

```
$ mkdir clientlibs
$ cd clientlibs
$ unzip GemStoneClientLibs3.7.6-x86_64.Linux.zip
```

Remember this location, you will need it below. The `lib/` directory of a GemStone server product tree
(`GemStone64Bit3.7.6-x86_64.Linux/lib`) also works.

### CuisGemStoneFFI Smalltalk code Installation

Clone the repository, or download it as a zip and unzip it:

```
git clone https://github.com/fiel-afb/CuisGemStoneFFI.git CuisGemStoneFFI
```

(branch `cuis` is the default branch of this repository; the upstream README is on branch `main`)

Start a Cuis image and execute, in a Workspace, in this order (the second is optional):

```smalltalk
Feature require: '/path/to/CuisGemStoneFFI/cuis/pkg/GemStoneFFI.pck.st'.
Feature require: '/path/to/CuisGemStoneFFI/cuis/pkg/Tests-GemStoneFFI.pck.st'.
```

If all goes well the Transcript shows the packages and what they pulled in (on a fresh Cuis 7.8 image):

```
Package WeakDictionaries successfully installed
Package Alien-Core successfully installed
Package FFI successfully installed
Package Network-Kernel successfully installed
Package GemStoneFFI successfully installed
Package Tests-GemStoneFFI successfully installed
```

Tell the FFI where the client libraries are, using the directory you saved above:

```smalltalk
GciInterface libraryDirectory: '/path/to/clientlibs'
```

Save the image.

### Regenerating the packages

The two `.pck.st` files in `cuis/pkg/` are generated from the Tonel sources in `src/` of this branch with Tonel-Pck
(https://github.com/fiel-afb/Tonel-Pck); do not edit them. `cuis/tonel-pck.json` gives the package names, revisions,
requires and descriptions. In an image with Tonel-Pck loaded (its README lists its prerequisites):

```smalltalk
Feature require: 'Tonel-Pck'.
TonelPck convert: '/path/to/CuisGemStoneFFI' config: '/path/to/CuisGemStoneFFI/cuis/tonel-pck.json' into: '/path/to/CuisGemStoneFFI/cuis/pkg'.
```

or headless: `/path/to/Tonel-Pck/tools/convert.sh /path/to/CuisGemStoneFFI/cuis/tonel-pck.json /path/to/CuisGemStoneFFI /path/to/CuisGemStoneFFI/cuis/pkg`.
This branch starts from upstream branch `main` at commit `78f7581` (tag `tag_v1.1`); `git diff main..cuis -- src/` is
every change of the port, and the commits under `cuis/` are the distribution.

## That's it, you're done!

There are examples in class methods of `GsSession` (`example1` to `example6`) that demonstrate how to log in
and out of GemStone and execute strings. Replace the placeholders in angle brackets with your stone, host,
NetLDI, user and password. The short form:

```smalltalk
| session |
session := GsSession newForGsVersion: '3.7.6' threadSafe: true
    stone: 'gs64stone' host: '<host>' netldi: '50377'.
session loginWithGsUser: 'DataCurator' password: '<password>'.
[ session executeString: '3 + 4' ] ensure: [ session logout ]    "7"
```

## Running the Unit Tests

The tests need a running stone and a configuration file; see `cuis/doc/running-the-tests.md`. In short:

```smalltalk
GemStoneFFITestCase configFile: '/path/to/gemstoneffi-test.conf'.
GsSessionTest buildSuite run.
```

By default the suite commits nothing to the stone.

## Documentation

- `cuis/doc/differences.md` — what the port changed in PharoGemStoneFFI's classes, and why; the bugs of the
  original fixed here
- `cuis/doc/safety-flags.md` — `nonBlocking:`, `probeNetldi:`, `timeout:`; off by default
- `cuis/doc/struct-layout.md` — how the C struct offsets are computed, and the limits
- `cuis/doc/running-the-tests.md` — configuration file, leak check, running against a shared stone

## License

MIT (see `LICENSE`). PharoGemStoneFFI is Copyright (c) 2021 GemTalk Systems, under the MIT license; the
port is Copyright (c) 2026 Andros. GemStone/S is a product of GemTalk Systems; its client
libraries are not part of this repository and come under their own license.

## Maintenance

The Cuis port is a patch series on top of upstream. Each series is an immutable branch named after the upstream commit it sits on (`cuis-78f7581` today); `cuis` is a moving pointer to the current series.
When upstream moves, a new series is created by rebasing the current one onto the new base (never by merging), the `git range-diff` between the two series is saved under `cuis/doc/`, `cuis/pkg` is regenerated with Tonel-Pck, the tests run, and only then `cuis` moves.
`cuis/patches/` is the same series as files (`git format-patch`, commits touching `src/` only): read them there if you prefer patches to branches; `git diff <base>..cuis -- src/` shows the whole change at once.
The script that does this lives with the house tooling (`sync-upstream.sh`); it refuses to rewrite a named series.
