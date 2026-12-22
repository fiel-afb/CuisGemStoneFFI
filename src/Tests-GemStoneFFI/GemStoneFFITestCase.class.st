"
Cuis: the abstract test case of PharoGemStoneFFI (gsVersion, host, netldi, stone), with these additions for a
run against a live stone (protocol 'cuis extensions'):

- Configuration from a key=value file (GemStoneFFITestCase configFile: '/path/to/gemstoneffi-test.conf'; by
  default gemstoneffi-test.conf next to the image), # starts a comment:
	gsVersion=3.7.6
	host=gemstone.example.com
	netldi=50377
	stone=gs64stone
	userName=DataCurator
	passwordFile=/home/me/.gemstone-password
	libraryDirectory=/opt/gemstone/clientlibs
	timeout=30
	allowCommit=false
  The password is read from passwordFile at each login and is not kept (PharoGemStoneFFI's tests use the
  literal 'swordfish'). userName defaults to DataCurator. timeout is set on the sessions of #loggedInSession.
- No commit by default. A test that would persist something in the stone calls #skipUnlessCommitAllowed first:
  unless allowCommit=true in the file (or GemStoneFFITestCase allowCommit: true after reading it), the test is
  skipped ('skipped: commit not allowed on this stone'). Cuis' SUnit has no skip: a skipped test ends at once,
  SUnit counts it as passed, and it is recorded in GemStoneFFITestCase class>>skipped (test -> reason), which a
  runner subtracts from the passes and reports. Never set allowCommit on a stone that others use.
- A leak check around every test that needs the stone (#needsStone): a watcher session takes the stone's
  System currentSessions before the test; after it, every session of the test still logged in (#sessionsOfTheTest:
  those of #loggedInSession, those the test made itself and left in GsSession's registry, and interfaces logged in
  during the test that only something else still holds, GciThreadSafeInterface class>>loggedInInterfaces) must
  have nothing to commit (System needsCommit false; a check that fails is a failure too, never taken as false),
  then those sessions are logged out, every session number that appeared during the test must be gone within 30
  s, and no GsSession logged in during the test may still be in GsSession's registry. The test fails otherwise
  (#sessionsLeft, each with its gem pid and client address). The check counts every session that appears in
  the stone during a test, whoever made it: run the suite on a stone where no other client logs in or out
  meanwhile, or read the pids and addresses of a failure before taking it as a leak.
- Two semantics. By default the sessions of the tests behave as PharoGemStoneFFI's (GciThreadSafeInterface with
  its flags off). After GemStoneFFITestCase safe: true, every session a test makes through #newGsSession (and
  #loggedInSession, the watcher, GsSessionTest class>>newSession) is made safe (#beSafe, of an extension package)
  before its login, so the same tests run on the non-blocking paths with deadlines. Tests of one semantics set
  the flags they need themselves.
- #assert:identicalTo:, which Cuis' TestCase does not have.
- The class variables are capitalized (GsVersion, Host, Netldi, Stone): Cuis refuses lowercase class variable
  names (Pharo: gsVersion, host, netldi, stone). The accessors are the same.
"
Class {
	#name : 'GemStoneFFITestCase',
	#superclass : 'TestCase',
	#instVars : [
		'mySessions',
		'watcher',
		'stoneBefore',
		'registryBefore',
		'interfacesBefore',
		'sessionsLeft'
	],
	#classVars : [
		'AllowCommit',
		'Safe',
		'ConfigFile',
		'Skipped',
		'PasswordFile',
		'Timeout',
		'UserName',
		'GsVersion',
		'Host',
		'Netldi',
		'Stone'
	],
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> allowCommit [
	"May tests commit on this stone? false unless the configuration says allowCommit=true (or #allowCommit: true)."
	^ AllowCommit == true
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> allowCommit: aBoolean [
	"true only on a stone of your own: the tests that commit then run (see the class comment)."
	AllowCommit := aBoolean == true
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> safe [
	"Are the sessions of the tests made safe (#beSafe) before their login? false unless #safe: true."
	^ Safe == true
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> safe: aBoolean [
	"true: run the tests in the semantics of #beSafe (see the class comment). Needs an extension package that defines #beSafe."
	Safe := aBoolean == true
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> applySafety: aGsSession [
	"Under #safe, make aGsSession safe (#beSafe of an extension package) before its login. Answers aGsSession."
	| itf |
	self safe ifTrue: [
		itf := aGsSession gciInterface.
		(itf respondsTo: #beSafe) ifFalse: [ ^ self error: 'GemStoneFFITestCase safe: true needs an extension package that defines #beSafe' ].
		itf beSafe ].
	^ aGsSession
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> newGsSession [
	"A session of the configuration, not logged in (made safe under #safe)."
	^ self applySafety: (GsSession newForGsVersion: self gsVersion threadSafe: true stone: self stone host: self host netldi: self netldi)
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> skipped [
	"The tests skipped since the last #resetSkipped: printString of the test -> the reason."
	^ Skipped ifNil: [ Skipped := Dictionary new ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> resetSkipped [
	Skipped := Dictionary new
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> configFile [
	^ ConfigFile ifNil: [ (Smalltalk imageName asFileEntry parent // 'gemstoneffi-test.conf') pathName ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> configFile: aPathString [
	"Read the configuration (see the class comment) from this file now."
	ConfigFile := aPathString.
	self loadConfig
]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> gsVersion [
^GsVersion

]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> gsVersion: aGsVersionString [
GsVersion := aGsVersionString
]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> host [
^Host
]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> host: hostOrIp [
Host := hostOrIp
]

{ #category : 'testing' }
GemStoneFFITestCase class >> isAbstract [
"Fix (not in PharoGemStoneFFI): compare the class (Pharo compares the class name, a Symbol, with the class, so it
is never true)."
^ self == GemStoneFFITestCase

]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> loadConfig [
	| path |
	path := self configFile.
	path asFileEntry exists ifFalse: [ ^ self error: 'no test configuration at ' , path , ' (see the GemStoneFFITestCase class comment)' ].
	AllowCommit := false.
	(path asFileEntry fileContents copyReplaceAll: (String with: Character cr) with: '') lines do: [ :line | | l i key value |
		l := line withBlanksTrimmed.
		(l isEmpty or: [ l first = $# ]) ifFalse: [
			i := l indexOf: $=.
			i = 0 ifTrue: [ ^ self error: path , ': line without =' ].
			key := (l copyFrom: 1 to: i - 1) withBlanksTrimmed.
			value := (l copyFrom: i + 1 to: l size) withBlanksTrimmed.
			key = 'gsVersion' ifTrue: [ GsVersion := value ].
			key = 'host' ifTrue: [ Host := value ].
			key = 'netldi' ifTrue: [ Netldi := value ].
			key = 'stone' ifTrue: [ Stone := value ].
			key = 'userName' ifTrue: [ UserName := value ].
			key = 'passwordFile' ifTrue: [ PasswordFile := value ].
			key = 'timeout' ifTrue: [ Timeout := value asNumber ].
			key = 'allowCommit' ifTrue: [ AllowCommit := value = 'true' ].
			key = 'libraryDirectory' ifTrue: [ GciInterface libraryDirectory: value ].
			key = 'password' ifTrue: [ ^ self error: path , ': password= is not accepted; use passwordFile=' ] ] ]
]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> netldi [
^Netldi
]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> netldi: netldiNameOrPort [
Netldi := netldiNameOrPort
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> password [
	"Read from passwordFile now; not kept."
	PasswordFile ifNil: [ ^ self error: 'no passwordFile in the test configuration' ].
	^ PasswordFile asFileEntry fileContents withBlanksTrimmed
]

{ #category : 'examples' }
GemStoneFFITestCase class >> simpleSetup [

	"Run this example, suitably edited for your environment,
	as a prerequisite to running tests that log in to GemStone.
	You will also need to set the path to a clientLibs directory:
	  GciInterface libraryDirectory: '/path/to/somewhere/clientlibs'
	Cuis: or GemStoneFFITestCase configFile: (see the class comment)."

	<example>

	self
		gsVersion: '3.7.0';
		host: 'localhost';
		netldi: 'gs64ldi';
		stone: 'gs64stone'


]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> stone [
^Stone
]

{ #category : 'acccessing' }
GemStoneFFITestCase class >> stone: stoneName [

Stone := stoneName
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> timeout [
	^ Timeout ifNil: [ 30 ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase class >> userName [
	^ UserName ifNil: [ 'DataCurator' ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> assert: actual identicalTo: expected [
	"Cuis: TestCase has no assert:identicalTo:."
	^ self assert: actual == expected
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> errorOf: aBlock [
	"The GciError that aBlock signals, or nil."
	^ [ aBlock value. nil ] on: GciError do: [ :e | e return: e ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> finishLeakWatch [
	"After the test: client-side registry and stone-side session numbers (see the class comment)."
	| clientLeft t0 now |
	clientLeft := GsSession allSessions asArray reject: [ :each | (registryBefore includes: each) or: [ each == watcher ] ].
	clientLeft do: [ :each | each logoutNoError ].
	watcher isLoggedIn ifFalse: [ watcher := self newWatcher ].
	t0 := Time localMillisecondClock.
	[ now := self stoneSessions.
	  sessionsLeft := now reject: [ :n | (stoneBefore includes: n) or: [ n = watcher gemSessionId ] ].
	  sessionsLeft notEmpty and: [ Time localMillisecondClock - t0 < 30000 ] ] whileTrue: [ (Delay forMilliseconds: 250) wait ].
	sessionsLeft := sessionsLeft collect: [ :n | self describeStoneSession: n ].
	clientLeft isEmpty ifFalse: [ sessionsLeft := sessionsLeft , { 'client registry: ' , clientLeft size printString } ].
	watcher logoutNoError
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> describeStoneSession: n [
	"'7 (gem pid 44323, client 198.51.100.7)': a session left in the stone, with what tells whose it is (see the
	class comment)."
	^ [ watcher executeStringAndFetchResultString: '| d | d := System descriptionOfSession: ' , n printString ,
		'. d isNil ifTrue: [ ''' , n printString , ' (gone)'' ] ifFalse: [ ''' , n printString , ' (gem pid '' , (d at: 2) printString , '', client '' , (d at: 11) asString , '')'' ]' ]
		on: Error do: [ :e | e return: n printString ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> loggedInSession [
	"A new session, logged in with the configuration and its timeout, logged out after the test."
	| s |
	s := self class newGsSession.
	s timeout: self class timeout.
	s loginWithGsUser: self class userName password: self class password.
	mySessions add: s.
	^ s
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> needsStone [
	"Does this test log in? (GciInterfaceTest and GsExternalByteStringTest do not.)"
	^ true
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> newWatcher [
	| w |
	w := self class newGsSession.
	w timeout: self class timeout.
	w loginWithGsUser: self class userName password: self class password.
	^ w
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> performTest [
	"Cuis: the leak check (see the class comment) around the test, and the skip (#skip:)."
	| tested uncommitted unchecked |
	self needsStone ifFalse: [ ^ self runSkippable: [ super performTest ] ].
	mySessions := OrderedCollection new.
	registryBefore := GsSession allSessions asArray.
	interfacesBefore := GciThreadSafeInterface loggedInInterfaces.
	watcher := self newWatcher.
	stoneBefore := self stoneSessions.
	[ self runSkippable: [ super performTest ] ] ensure: [
		tested := self sessionsOfTheTest.
		uncommitted := OrderedCollection new.
		unchecked := OrderedCollection new.
		tested do: [ :itf |
			[ (itf executeString: 'System needsCommit') == true ifTrue: [ uncommitted add: itf ] ]
				on: Error do: [ :e | unchecked add: e messageText asString. e return: nil ] ].
		mySessions do: [ :s | s logoutNoError ].
		tested do: [ :itf | itf logoutNoError ].
		self finishLeakWatch ].
	self assert: unchecked isEmpty description: [ 'needsCommit could not be checked at the end of the test: ' , unchecked asArray printString ].
	self assert: uncommitted isEmpty description: [ uncommitted size printString , ' session(s) of the test had uncommitted changes at its end' ].
	self assert: sessionsLeft isEmpty description: [ 'sessions left after the test: ' , sessionsLeft printString ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> runSkippable: aBlock [
	"Run the test; a #skip: ends it and records it in GemStoneFFITestCase class>>skipped."
	^ aBlock on: GemStoneFFITestSkip do: [ :e |
		GemStoneFFITestCase skipped at: self printString put: e messageText.
		e return: nil ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> skip: aReason [
	"End this test now, as skipped (see the class comment)."
	^ GemStoneFFITestSkip new signal: 'skipped: ' , aReason
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> skipUnlessCommitAllowed [
	"The test commits: skip it unless the configuration allows commits on this stone."
	self class allowCommit ifFalse: [ self skip: 'commit not allowed on this stone' ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> quoted: aString [
	"A Smalltalk string literal."
	^ '''' , (aString copyReplaceAll: '''' with: '''''') , ''''
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> sessionsOfTheTest [
	"The interfaces of every session the test logged in that is still logged in (see the class comment), without
	the watcher's."
	| all |
	all := IdentitySet new.
	mySessions do: [ :s | all add: s gciInterface ].
	(GsSession allSessions asArray reject: [ :s | s isNil or: [ registryBefore includes: s ] ]) do: [ :s | all add: s gciInterface ].
	(GciThreadSafeInterface loggedInInterfaces reject: [ :i | interfacesBefore includes: i ]) do: [ :i | all add: i ].
	all remove: watcher gciInterface ifAbsent: [ nil ].
	^ all asArray select: [ :i | i isLoggedIn ]
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> sessionsLeft [
	^ sessionsLeft
]

{ #category : 'cuis extensions' }
GemStoneFFITestCase >> stoneSessions [
	"System currentSessions of the stone, as seen by the watcher."
	^ ((watcher executeStringAndFetchResultString: 'System currentSessions inject: String new into: [ :a :n | a , n printString , '' '' ]' maxResultSize: 8192)
		substrings collect: [ :t | t asNumber ]) asArray
]
