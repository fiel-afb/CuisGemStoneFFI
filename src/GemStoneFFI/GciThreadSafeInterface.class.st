"
The class used to call the thread-safe GCI via the Pharo FFI.

Instance Variables:
-session (ExternalData) - a reference to the GciSession object in C heap memory. All Gci thread safe calls take the session as an argument.

Cuis: the calls go through the Cuis FFI (<cdecl:> pragmas; see GciInterface and GciTypes). #session is an
ExternalAddress. Instance variables of the Cuis port (protocol 'cuis extensions'):
-nonBlocking (Boolean) - false (the default): #executeString: and #executeStringAndFetchResult... call the
 blocking GCI functions PharoGemStoneFFI calls (GciTsExecute_, GciTsExecuteFetchBytes), and the Cuis VM stops
 until the gem answers. true: they start the execution with GciTsNbExecute and wait in Smalltalk Delays
 (#waitForNbResult), so the VM keeps running and #timeout applies; on Unix the login is GciTsNbLogin, within
 the deadline.
-probeNetldi (Boolean) - false (the default): the login is the blocking GciTsLogin, as in PharoGemStoneFFI.
 true: before a blocking GciTsLogin (Windows; Unix without nonBlocking) the NetLDI of the gem NRS is probed over
 TCP within the deadline (#probeNetldiOf:).
-timeout (nil or seconds) - deadline of the waits done in Smalltalk: every #waitForNbResult (the result of
 #executeStringNb:, and every execution when nonBlocking) and the login when nonBlocking or probeNetldi (60 s
 when nil). nil (the default): no deadline, as in PharoGemStoneFFI. When a call passes it, the gem gets a soft
 break (GciTsBreak, GemStone error 6003); if it does not answer 5 s later, the session is dropped
 (GciTsNbLogout).
 The three are off by default: this class behaves as PharoGemStoneFFI's. An extension package may add one
 switch that turns them on together (#beSafe).
-keepErrorContext (Boolean) - false (default): the GsProcess left suspended by an error is discarded
 (GciTsClearStack) and the error's OOPs released before the GciError is signaled. true: they stay in the gem,
 and an extension package may keep the suspended process (#suspendProcessOf:, a hook for an
 extension; without it they just stay, as in PharoGemStoneFFI). The GciError is a value either way.
-inCall (Boolean) - a non-blocking call is in progress: from #executeStringNb: until its result is fetched
 (#blockAndFetchNbResultWithMaxSize:) or the session is gone, and around every wait (#call:).
-properties (IdentityDictionary or nil) - state of packages that extend this class (a Cuis package cannot add
 instance variables to a class of another package): an extension package keeps its state
 here. Emptied by #forgetSession, after the extensions were told (#endSuspendedProcesses).
-sessionGuard (GsSessionGuard or nil) - while logged in, an object that holds only the GciSession handle and the
 library path and knows only GciTsNbLogout (#guardSession). It is the executor of my finalization: if I am garbage
 collected while still logged in (the program dropped its GsSession and everything else that reached me without a
 logout), it logs the session out, so the gem does not stay until the VM quits. A logout removes the registration.
 While logged in I am also in a weak registry of the class (#loggedInInterfaces), so that GsSession
 class>>logoutAll reaches a session that only an object of an extension package still holds.

Cuis: #newForGsVersion: checks the client library before answering the interface (#checkClientLibrary): its
version (GciTsVersion) must be the one asked for, and GemStoneFFI must know the C structures for that version
(#checkStructLayoutsForVersion:); otherwise GsVersionError, before any session exists. What this proves, and what
it does not: the library has no sizeof() at run time, so the sizes of its own structures cannot be read. The check
is (1) the version is in the range whose headers were read (#knownStructSizes) and (2) the layouts computed here
from #fieldsDesc have the sizes written down from those headers (internal consistency: a fieldsDesc edited by
mistake is caught). A library whose structures differ from those headers, with a version in the range, is NOT
detected.

Cuis: with the flags off, each selector of PharoGemStoneFFI makes the GCI calls it makes there. Whatever the
flags, the waits of the non-blocking protocol (#getNbCallStatusWithMaxDelay:, #blockAndFetchNbResult) are
Smalltalk Delays around GciTsNbPoll with a 0 timeout, so the Cuis VM keeps running other processes while the gem
works (Pharo passes the delay to GciTsNbPoll, which blocks the VM); the answers are the same. With nonBlocking,
GciTsExecuteFetchBytes, which has no non-blocking variant, is replaced by GciTsNbExecute of the source and then
GciTsExecuteFetchBytes of 'self' in the context of its result (#nbExecuteStringAndFetchResultBytes:...). Login
with nonBlocking: on Unix, GciTsNbLogin; on Windows (where gcits.hf has no GciTsNbLogin) the blocking GciTsLogin,
probed first if probeNetldi, which still blocks if that NetLDI accepts the connection and then does not answer.
GciTsLogout blocks in every case.
"
Class {
	#name : 'GciThreadSafeInterface',
	#superclass : 'GciInterface',
	#instVars : [
		'session',
		'timeout',
		'keepErrorContext',
		'inCall',
		'properties',
		'sessionGuard',
		'nonBlocking',
		'probeNetldi'
	],
	#classVars : [
		'KnownStructSizes',
		'LoggedIn'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'constants' }
GciThreadSafeInterface class >> fileNameStem [

"Gci Lbraries are named this way:
  libgcirpc-ver1.ver2.ver3-mmodel.ext"
^ 'libgcits-'
]

{ #category : 'testing' }
GciThreadSafeInterface class >> isThreadSafe [
	^ true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> defaultLoginTimeout [
	"Seconds allowed for a login when #timeout is nil."
	^ 60
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> supportsNbLogin [
	"GciTsNbLogin and GciTsNbLoginFinished are declared #if defined(FLG_UNIX) in gcits.hf and are not exported by the Windows DLL."
	^ self isWindows not
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> checkStructLayoutsForVersion: aVersionString [
	"What it checks (see the class comment): (1) the version is in the range whose headers were read: its major.minor
	is in #knownStructSizes and it is not older than GsSession class>>minGsVersionString; (2) the C structures as
	GemStoneFFI lays them out (GciStructLayout, from #fieldsDesc) have the sizeof() written down from those headers.
	Both sides of (2) are in this image: it is internal consistency, not a measure of the library. A version out of
	the range, or a size that does not match, signals GsLayoutError (a GsVersionError whose fault is this package's
	table, isClient nil). Answers true."
	| key sizes |
	key := self majorMinorOf: aVersionString.
	sizes := self knownStructSizes at: key ifAbsent: [
		^ GsLayoutError signalNoStructLayoutsFor: aVersionString known: self knownStructSizes keys asSortedCollection asArray ].
	(self version: aVersionString isOlderThan: GsSession minGsVersionString) ifTrue: [
		^ GsVersionError newForRequiredVersion: GsSession minGsVersionString actualVersion: aVersionString asString isClient: true ].
	sizes keysAndValuesDo: [ :className :expected | | computed |
		computed := (Smalltalk at: className) layout byteSize.
		computed = expected ifFalse: [
			^ GsLayoutError signalStruct: className size: computed expected: expected version: aVersionString ] ].
	^ true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> knownStructSizes [
	"major.minor -> (structure class name -> sizeof() in the C headers, x86-64).
	3.7: read from gci.ht and gcits.ht of 3.7.6 (GciErrSType 2168, GciTsObjInfo 40), and taken for every 3.7.x from
	GsSession class>>minGsVersionString (3.7.1) on: that is an assumption (GemTalk keeps these structures within a
	minor version), not a measure; the library cannot tell its sizes at run time. Add a major.minor only after
	reading its headers."
	^ KnownStructSizes ifNil: [
		KnownStructSizes := Dictionary new.
		KnownStructSizes at: '3.7' put: (Dictionary new at: #GciErrSType put: 2168; at: #GciTsObjInfo put: 40; yourself).
		KnownStructSizes ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> version: aVersionString isOlderThan: otherVersionString [
	"Compare dotted versions number by number ('3.7.0' is older than '3.7.1'; a part that is not a number counts 0)."
	| a b |
	a := (aVersionString asString findTokens: '.') collect: [ :p | (p allSatisfy: [ :c | c isDigit ]) ifTrue: [ p asNumber ] ifFalse: [ 0 ] ].
	b := (otherVersionString asString findTokens: '.') collect: [ :p | (p allSatisfy: [ :c | c isDigit ]) ifTrue: [ p asNumber ] ifFalse: [ 0 ] ].
	1 to: (a size max: b size) do: [ :i | | x y |
		x := i <= a size ifTrue: [ a at: i ] ifFalse: [ 0 ].
		y := i <= b size ifTrue: [ b at: i ] ifFalse: [ 0 ].
		x = y ifFalse: [ ^ x < y ] ].
	^ false
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> loggedInInterfaces [
	"The interfaces logged in now (a weak registry: one the program dropped is not kept alive by it). GsSession
	class>>logoutAll uses it to reach sessions that only an object of an extension package still holds."
	^ (LoggedIn ifNil: [ #() ]) asArray select: [ :each | each notNil and: [ each hasLiveSession ] ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> loggedInRegistry [
	^ LoggedIn ifNil: [ LoggedIn := WeakIdentitySet new ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> majorMinorOf: aVersionString [
	"'3.7.6' -> '3.7'"
	| parts |
	parts := aVersionString asString findTokens: '.'.
	parts size < 2 ifTrue: [ ^ GsLayoutError signalNoStructLayoutsFor: aVersionString known: self knownStructSizes keys asSortedCollection asArray ].
	^ (parts at: 1) , '.' , (parts at: 2)
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface class >> newForGsVersion: gsVersionString [
	"Cuis: the library is checked before the interface is answered (#checkClientLibrary): its version must be
	gsVersionString, and the C structures must have the sizes known for it. Otherwise GsVersionError."
	^ (super newForGsVersion: gsVersionString) checkClientLibrary; yourself
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> checkClientLibrary [
	"The version the library reports (GciTsVersion) must be the one this interface was made for, and GemStoneFFI
	must know the layout of the C structures for it. GsVersionError otherwise (isClient true)."
	| actual |
	actual := self gciVersionStringShort.
	actual = gsVersionString ifFalse: [
		^ GsVersionError newForRequiredVersion: gsVersionString actualVersion: actual isClient: true ].
	self class checkStructLayoutsForVersion: actual
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> abandonLogin: aGciSession tracker: tracker [
	"A non-blocking login that passed its deadline: no GciTs call is valid on it until it finishes, and the
	library's login thread may still read the strings. A background process asks every half second (up to 10
	minutes); if the login got in, it logs out; then it frees the strings."
	[ | x e r t0 |
		x := ByteArray new: 4.
		e := GciErrSType externalNew.
		t0 := Time localMillisecondClock.
		[ r := [ self ffiDo: [ self gciTsNbLoginFinished: aGciSession executedSessInit: x gsError: e getHandle ] ] on: Error do: [ :k | k return: -1 ].
		  r = 0 and: [ Time localMillisecondClock - t0 < 600000 ] ] whileTrue: [ (Delay forMilliseconds: 500) wait ].
		r = 1 ifTrue: [ [ self ffiDo: [ self gciTsNbLogout: aGciSession gsError: e getHandle ] ] on: Error do: [ :k | k return: nil ] ].
		e free.
		r = 0 ifFalse: [ tracker freeAll ] ]
			forkAt: Processor userBackgroundPriority
]

{ #category : 'assertions' }
GciThreadSafeInterface >> assertLoggedIn [

self isLoggedIn ifFalse:[ self error: 'Session is not yet logged in!']
]

{ #category : 'assertions' }
GciThreadSafeInterface >> assertNotLoggedIn [

self isLoggedIn ifTrue:[ self error: 'Session is already logged in']
]

{ #category : 'remote execution (nonblocking)' }
GciThreadSafeInterface >> blockAndFetchNbResult [

"Blocks until the result of a previous non-blocking executeString method is ready.
Raises an exception if an error occurs or if the result is larger than 1024 bytes
(use the blockAndFetchNbResultWithMaxSize: method in that case).
Otherwise returns the result object execution which must be true, false, nil, a SmallInteger
a ByteArray, aString or a Symbol.
To check the nonblocking call status without blocking use the method: getNbCallStatusWithMaxDelay: 0"

^ self blockAndFetchNbResultWithMaxSize: 1024

]

{ #category : 'remote execution (nonblocking)' }
GciThreadSafeInterface >> blockAndFetchNbResultWithMaxSize: maxSize [

"Blocks until the result of a previous non-blocking executeString method is ready.
Raises an exception if an error occurs or if the result is larger than maxSize bytes
(use the blockAndFetchNbResultWithMaxSize: method in that case).
Otherwise returns the result object execution which must be true, false, nil, a SmallInteger
a ByteArray, aString or a Symbol.
To check the nonblocking call status without blocking use the method: getNbCallStatusWithMaxDelay: 0
Cuis: waits first with #waitForNbResult (Delays and #timeout); then GciTsNbResult no longer blocks."

|tracker  result  gsError localResult |
self assertLoggedIn .
self waitForNbResult.
tracker := GsMemoryTracker new.
gsError := GciErrSType externalNew .
tracker add: gsError.
result := self ffiDo: [ self gciTsNbResult: session gsError: gsError getHandle ].
"Cuis: the call started by #executeStringNb: is over."
inCall := false.
result == self class oopIllegal
	ifTrue:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
tracker freeAll. "No error, so done with this."
gsError := nil. "Get freed C memory off the stack"
result == self class oopNil ifTrue:[ ^ nil ].
localResult := self class asLocalObject: result.
^ localResult == Object "Means we could not easily convert it to a Pharo immediate object"
	ifTrue:[self doFetchResultByteObject: result maxResultSize: maxSize tracker: tracker]
	ifFalse:[ localResult ]. "nil, Boolean or Integer take this path"
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> call: aBlock [
	"Mark a non-blocking call in progress around aBlock, so that a background process (of an extension
	package, say) does not make a second GCI call on the
	session meanwhile. The mark is put back as it was: a call started by #executeStringNb: stays marked until its
	result is fetched."
	| saved |
	saved := inCall == true.
	inCall := true.
	^ aBlock ensure: [ inCall := saved ]
]

{ #category : 'error handling' }
GciThreadSafeInterface >> checkGciResult: gciResult gsError: gsError tracker: tracker [

"Cuis: newForError:tracker:interface: (Pharo: newForError:tracker:), as every error of this class, so that the
error goes through #prepareError: before it is signaled: a fatal error forgets the session (otherwise the
interface keeps a dead GciSession and the next call crashes or fails obscurely), and the GsProcess suspended at
the error, if any, is discarded unless #keepErrorContext."
gciResult >= 0 ifTrue:[ ^ self ].

"Call failed, return an exception"
^ GciError newForError: gsError tracker: tracker interface: self
]

{ #category : 'error handling' }
GciThreadSafeInterface >> checkSpaceForBufferSize: bufSize resultSize: resultSize tracker: tracker [

	resultSize <= bufSize ifTrue:[ ^ self ]. "We have enough room"
	^ [self error: ('Result buffer size (' , bufSize asString,
		  ') is too small (Gci returned ' , resultSize asString,
		  ' bytes)')] ensure:[ tracker freeAll ].
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> clearStackOf: processOop [
	"GciTsClearStack: discard the GsProcess suspended at an error. Answers whether the GCI confirmed."
	| gsError r |
	session ifNil: [ ^ false ].
	gsError := GciErrSType externalNew.
	r := [ self ffiDo: [ self gciTsClearStack: session gsProcess: processOop gsError: gsError getHandle ] ] ensure: [ gsError free ].
	^ r = 1
]

{ #category : 'remote execution' }
GciThreadSafeInterface >> doExecuteString: sourceString tracker: tracker [

"Executes sourceString which is expected to return a Boolean, SmallInteger, String, Symbol or ByteArray not larger than 1024 bytes.
Raises an error if the remote execute fails or if the result of the remote execute is larger than 1024.
Cuis: GciError newForError:tracker:interface: (see #checkGciResult:gsError:tracker:). Blocking, as in Pharo;
#executeString: calls #doExecuteStringNb:tracker: instead when #nonBlocking."

	| result gciResult gsError srcCstring |
	srcCstring := self
		              convertStringToExternalArgOrNull: sourceString
		              memoryTracker: tracker.
	gsError := GciErrSType externalNew.
	tracker add: gsError.
	gciResult := self ffiDo:[ self
		             gciTsExecute_: session
		             sourceString: srcCstring getHandle
		             sourceStringSize: srcCstring sizeNoNull
		             sourceOop: self class OOP_CLASS_STRING
		             contextObject: self class oopNil
		             symbolList: self class oopNil
		   		       flags: 0
					 envId: 0
		             gsError: gsError getHandle ].
	gciResult == self class oopIllegal 
		ifTrue:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
	result := self class asLocalObject: gciResult.
	^ result == Object
		ifTrue:[ self doFetchResultByteObject: gciResult maxResultSize: 1024 tracker: tracker ]
		ifFalse:[ result ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> doExecuteStringNb: sourceString tracker: tracker [
	"#doExecuteString:tracker: when #nonBlocking: GciTsNbExecute + #waitForNbResult (Delays, #timeout) +
	GciTsNbResult instead of the blocking GciTsExecute_; the same answers."
	| result gciResult |
	gciResult := self nbExecuteToOop: sourceString context: self class oopNil tracker: tracker.
	result := self class asLocalObject: gciResult.
	^ result == Object
		ifTrue:[ self doFetchResultByteObject: gciResult maxResultSize: 1024 tracker: tracker ]
		ifFalse:[ result ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> nbExecuteToOop: sourceString context: contextOop tracker: tracker [
	"GciTsNbExecute of sourceString (a String, as GciTsExecute_ takes it) + #waitForNbResult + GciTsNbResult:
	the OOP of the result, or a GciError signaled."
	| gciResult gsError srcCstring |
	srcCstring := self
		              convertStringToExternalArgOrNull: sourceString
		              memoryTracker: tracker.
	gsError := GciErrSType externalNew.
	tracker add: gsError.
	gciResult := self ffiDo:[ self
		             gciTsNbExecute: session
		             sourceString: srcCstring getHandle
		             sourceOop: self class OOP_CLASS_STRING
		             contextObject: contextOop
		             symbolList: self class oopNil
		             flags: 0
		             envId: 0
		             gsError: gsError getHandle ].
	gciResult == 1
		ifFalse:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
	self waitForNbResult.
	gciResult := self ffiDo: [ self gciTsNbResult: session gsError: gsError getHandle ].
	gciResult == self class oopIllegal
		ifTrue:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
	^ gciResult
]

{ #category : 'remote execution' }
GciThreadSafeInterface >> doFetchResultByteObject: oop maxResultSize: maxSize tracker: tracker [

	| objInfo result gciResult resultBuffer gsError isSymbol classOop |
	self assertLoggedIn.
	resultBuffer := GsExternalByteString new: maxSize .
	tracker add: resultBuffer.
	gsError := GciErrSType externalNew.
	tracker add: gsError.
	objInfo := GciTsObjInfo externalNew.
	tracker add: objInfo.
	gciResult := self ffiDo:[ self
		             gciTsFetchObjInfo: session
		             object: oop
		             addToExportSet: 0
		             resultInfo: objInfo getHandle
		             resultBuffer: resultBuffer getHandle
		             resultBufferSize: resultBuffer size
		             gsError: gsError getHandle ].
	self checkGciResult: gciResult gsError: gsError tracker: tracker.
	self
		checkSpaceForBufferSize: maxSize
		resultSize: gciResult
		tracker: tracker.

	classOop := objInfo objClass.
	classOop == self class OOP_CLASS_BYTE_ARRAY ifTrue: [
		result := resultBuffer asByteArrayOfSize: gciResult.
		^ result ].

	isSymbol := classOop == self class OOP_CLASS_SYMBOL.
	(isSymbol or: [ classOop == self class OOP_CLASS_STRING ]) ifFalse: [
		| msg |
		msg := 'Expected GemStone object to have class OOP_CLASS_STRING but it has class '
		       , classOop asString.
		^ Error signal: msg ].
	result := resultBuffer asByteStringOfSize: gciResult.
	isSymbol ifTrue: [ result := result asSymbol ].
	^ result
]

{ #category : 'remote execution' }
GciThreadSafeInterface >> executeString: sourceString [

"Executes sourceString which is expected to return a Boolean, SmallInteger, String, Symbol or ByteArray not larger than 1024 bytes.
Raises an error if the remote execute fails or if the result of the remote execute is larger than 1024."

	| tracker |
	self assertLoggedIn.
	tracker := GsMemoryTracker new.
	"Cuis: #nonBlocking selects GciTsNbExecute (#doExecuteStringNb:tracker:) over the blocking GciTsExecute_."
	self isNonBlocking ifTrue: [
		[ ^ self doExecuteStringNb: sourceString tracker: tracker ] ensure:[ tracker freeAll ] ].
	[ ^ self doExecuteString: sourceString tracker: tracker ] ensure:[ tracker freeAll ].

]

{ #category : 'remote execution (nonblocking)' }
GciThreadSafeInterface >> executeStringAndDetachNb: sourceString [

"Starts remote execution of the string sourceString and tells the gem to stop servicing
the client and ignore disconnects.
Returns true if the execution was started and raises and exception on error.
Requires GemStone v3.7.1 or later.
Cuis: gsError getHandle (the callouts take void*)."

|tracker srcCstring result gsError|

self assertLoggedIn .
tracker := GsMemoryTracker new.
srcCstring := self convertStringToExternalArgOrNull: sourceString  memoryTracker: tracker.
gsError := tracker add: GciErrSType externalNew .

result := self ffiDo:[ self gciTsNbExecute: session
		 sourceString: srcCstring getHandle
		 sourceOop: self class OOP_CLASS_STRING
		 contextObject: self class oopNil
		 symbolList: self class oopNil
		 flags: self class GCI_PERFORM_DETACH
		 envId: 0
		 gsError: gsError getHandle ].
result ~~ 1 ifTrue:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
tracker freeAll.
^ true
]

{ #category : 'remote execution' }
GciThreadSafeInterface >> executeStringAndFetchResultByteArray: sourceString maxResultSize: maxSize [

"Executes sourceString which is expected to return a ByteArray of no more than maxSize elements."
^ self executeStringAndFetchResultBytes: sourceString maxResultSize: maxSize asByteArray: true

]

{ #category : 'remote execution' }
GciThreadSafeInterface >> executeStringAndFetchResultBytes: sourceString maxResultSize: maxSize asByteArray: asByteArrayBoolean [

	"Executes sourceString which is expected to return a byte object.
If asByteArrayBoolean is true, then the result is expected to be a ByteArray.
If asByteArrayBoolean is false, then the result expected to be a BytesString.

Raises an error if the remote execute fails or if the result of the remote execute is larger than
maxSize.
Cuis: gsError getHandle. Blocking, as in Pharo; when #nonBlocking,
#nbExecuteStringAndFetchResultBytes:maxResultSize:asByteArray: instead."

	| tracker srcCstring gciResult result resultBuffer gsError |
	self assertLoggedIn.
	self isNonBlocking ifTrue: [
		^ self nbExecuteStringAndFetchResultBytes: sourceString maxResultSize: maxSize asByteArray: asByteArrayBoolean ].
	tracker := GsMemoryTracker new.
	srcCstring := self
		              convertStringToExternalArgOrNull: sourceString
		              memoryTracker: tracker.
	resultBuffer := tracker add:
		                (GsExternalByteString newWithNull: maxSize).
	gsError := tracker add: GciErrSType externalNew.

	gciResult := self ffiDo:[ self
		             gciTsExecuteFetchBytes: session
		             sourceString: srcCstring getHandle
		             sourceStringSize: srcCstring sizeNoNull
		             sourceOop: self class OOP_CLASS_STRING
		             contextObject: self class oopNil
		             symbolList: self class oopNil
		             resultBuffer: resultBuffer getHandle
		             resultBufferSize: resultBuffer size
		             gsError: gsError getHandle ].
	self checkGciResult: gciResult gsError: gsError tracker: tracker.
	self
		checkSpaceForBufferSize: maxSize
		resultSize: gciResult
		tracker: tracker.
	result := asByteArrayBoolean
		          ifTrue: [ resultBuffer asByteArrayOfSize: gciResult ]
		          ifFalse: [ resultBuffer asByteStringOfSize: gciResult ].
	tracker freeAll.
	^ result
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> nbExecuteStringAndFetchResultBytes: sourceString maxResultSize: maxSize asByteArray: asByteArrayBoolean [
	"#executeStringAndFetchResultBytes:maxResultSize:asByteArray: when #nonBlocking. GciTsExecuteFetchBytes has no
	non-blocking variant, so: the source runs with GciTsNbExecute (#waitForNbResult: Delays, #timeout), then
	GciTsExecuteFetchBytes of 'self' in the context of its result fetches the bytes. That second call runs no code of
	the caller, and it makes the same checks, errors and answers as the blocking path (a byte object with one byte
	per character, at most maxSize bytes).
	GciTsNbResult put the result in the export set of the gem, where GciTsExecuteFetchBytes puts nothing: once
	its bytes are fetched, the result is released (#releaseNbResult:), so that the export set stays as the
	blocking path leaves it."
	| tracker resultOop srcCstring gciResult result resultBuffer gsError |
	tracker := GsMemoryTracker new.
	[ resultOop := self nbExecuteToOop: sourceString context: self class oopNil tracker: tracker.
	  srcCstring := self convertStringToExternalArgOrNull: 'self' memoryTracker: tracker.
	  resultBuffer := tracker add: (GsExternalByteString newWithNull: maxSize).
	  gsError := tracker add: GciErrSType externalNew.
	  gciResult := self ffiDo:[ self
		             gciTsExecuteFetchBytes: session
		             sourceString: srcCstring getHandle
		             sourceStringSize: srcCstring sizeNoNull
		             sourceOop: self class OOP_CLASS_STRING
		             contextObject: resultOop
		             symbolList: self class oopNil
		             resultBuffer: resultBuffer getHandle
		             resultBufferSize: resultBuffer size
		             gsError: gsError getHandle ].
	  self releaseNbResult: resultOop.
	  self checkGciResult: gciResult gsError: gsError tracker: tracker.
	  self checkSpaceForBufferSize: maxSize resultSize: gciResult tracker: tracker.
	  result := asByteArrayBoolean
		          ifTrue: [ resultBuffer asByteArrayOfSize: gciResult ]
		          ifFalse: [ resultBuffer asByteStringOfSize: gciResult ] ]
		ensure: [ tracker freeAll ].
	^ result
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> releaseNbResult: oop [
	"Release in the gem the result of a non-blocking execution that was only read, unless it is a special OOP
	(nil, a Boolean, a SmallInteger...: never in the export set) or the program holds it (#unheldOopsAmong:).
	A failed release does not hide the answer: the OOP then stays in the export set until the logout."
	(oop bitAnd: 6) = 0 ifFalse: [ ^ self ]. "an immediate value (tag bits)"
	[ self releaseOopsInGem: (self unheldOopsAmong: { oop }) ] on: Error do: [ :e | e return: nil ]
]

{ #category : 'remote execution' }
GciThreadSafeInterface >> executeStringAndFetchResultString: sourceString [

"Compiles and executes sourceString on GemStone. Assumes the result of the executing is a String object.
Returns a ByteString on success or raises an exception if an error occurs."
^ self executeStringAndFetchResultString: sourceString maxResultSize: 1024

]

{ #category : 'remote execution' }
GciThreadSafeInterface >> executeStringAndFetchResultString: sourceString maxResultSize: anInt [

^ self executeStringAndFetchResultBytes: sourceString maxResultSize: anInt asByteArray: false

]

{ #category : 'remote execution (nonblocking)' }
GciThreadSafeInterface >> executeStringNb: sourceString [

"Starts remote execution of the string sourceString.
Returns true if the execution was started and raises and exception on error.
Cuis: gsError getHandle (the callouts take void*). Once started, the call is marked in progress (inCall) until
its result is fetched (#blockAndFetchNbResultWithMaxSize:) or the session is gone, so that no background process
(of an extension package, say) makes a GCI call on the session meanwhile."
|tracker srcCstring result gsError|

self assertLoggedIn .
tracker := GsMemoryTracker new.
srcCstring := self convertStringToExternalArgOrNull: sourceString  memoryTracker: tracker.
gsError := tracker add: GciErrSType externalNew .

result := self ffiDo:[ self gciTsNbExecute: session
		 sourceString: srcCstring getHandle
		 sourceOop: self class OOP_CLASS_STRING
		 contextObject: self class oopNil
		 symbolList: self class oopNil
		 flags: 0
		 envId: 0
		 gsError: gsError getHandle ].
result ~~ 1 ifTrue:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
inCall := true.
tracker freeAll.
^ true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> forgetSession [
	"The gem side is gone: no session, no call in progress, and nothing that extensions kept about it; my
	finalization is no longer needed (#guardSession), nor my place among the logged-in interfaces. Before the
	properties go, an extension package that kept suspended processes ends them
	(#endSuspendedProcesses, a hook: the gem dropped them with the session; their objects must know)."
	(self respondsTo: #endSuspendedProcesses) ifTrue: [ [ self endSuspendedProcesses ] on: Error do: [ :e | e return: nil ] ].
	session := nil.
	properties := nil.
	inCall := false.
	self class loggedInRegistry remove: self ifAbsent: [ nil ].
	sessionGuard ifNotNil: [ :guard |
		sessionGuard := nil.
		FinalizationRegistry default remove: self ifAbsent: [ nil ].
		guard forget ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> guardSession [
	"Just logged in: register my finalization (the Cuis FinalizationRegistry, ephemerons), with as executor a
	GsSessionGuard that holds only the GciSession handle and the library path (see the class comment); it does not
	reach me, so it does not keep me alive. And join the weak registry of logged-in interfaces."
	| guard |
	guard := GsSessionGuard session: session library: gsLibraryPath.
	sessionGuard := guard.
	FinalizationRegistry default add: self executor: (ObjectFinalizer new receiver: guard selector: #sessionCollected).
	self class loggedInRegistry add: self
]

{ #category : 'cuis ffi calls' }
GciThreadSafeInterface >> gciTsBreak: sess hard: hardBool gsError: gsError [
	"BoolType GciTsBreak(GciSession sess, BoolType hard, GciErrSType *err)"
	<cdecl: int32 'GciTsBreak' (void* int32 void*)>
	^ self externalCallFailed
]

{ #category : 'cuis ffi calls' }
GciThreadSafeInterface >> gciTsClearStack: sess gsProcess: gsProcess gsError: gsError [
	"BoolType GciTsClearStack(GciSession sess, OopType gsProcess, GciErrSType *err)"
	<cdecl: int32 'GciTsClearStack' (void* uint64 void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsExecuteFetchBytes: sess sourceString: sourceString sourceStringSize: sourceStringSize sourceOop: sourceOop contextObject: contextObject symbolList: symbolList resultBuffer: resultBuffer resultBufferSize: resultBufferSize gsError: gsError [
	"int64 GciTsExecuteFetchBytes(void * sess, const char* sourceString, int64 sourceStringSize, OopType sourceOop, OopType contextObject, OopType symbolList, char *resultBuffer, int64 resultBufferSize, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:); every pointer is void*, OopType is uint64."
	<cdecl: int64 'GciTsExecuteFetchBytes' (void* void* int64 uint64 uint64 uint64 void* int64 void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsExecute_: sess sourceString: sourceString sourceStringSize: sourceStringSize sourceOop: sourceOop contextObject: contextObject symbolList: symbolList flags: flags envId: envId gsError: gsError [
	"OopType GciTsExecute_(void * sess, const char* sourceString, int64 sourceStringSize, OopType sourceOop, OopType contextObject, OopType symbolList, int flags, ushort envId, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:). The C prototype above is gcits.hf's: it answers an OopType, so the
	pragma says uint64 (Pharo declares int64)."
	<cdecl: uint64 'GciTsExecute_' (void* void* int64 uint64 uint64 uint64 int32 uint16 void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsFetchObjInfo: sess object: objId addToExportSet: aBoolean resultInfo: aGciTsObjInfo resultBuffer: resultBuffer resultBufferSize: resultBufferSize gsError: gsError [
	"int64 GciTsFetchObjInfo(void *sess, OopType objId, BoolType aBoolean, GciTsObjInfo *aGciTsObjInfo, char * resultBuffer, size_t resultBufferSize, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:)."
	<cdecl: int64 'GciTsFetchObjInfo' (void* uint64 int32 void* void* uint64 void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsLoginToStone: stnNrs hostUserId: hostUid hostPassword: hostPw hostPwIsEncrypted: hostPwEnc gemNrs: gemNrs gsUserId: gsUid gsPassword: gsPw loginFlags: lFlags haltOnErrorNum: haltNum executedSessInit: aBoolPtr err: gsErrSType [
	"Low level FFI call to login using the Gci thread-safe library.
	void * GciTsLogin(const char *stnNrs, const char *hostUid, const char *hostPw, int32 hostPwEnc, const char *gemNrs, const char *gsUid, const char *gsPw, uint32 lFlags, int32 haltNum, int32 *aBoolPtr, GciErrSType *gsErrSType)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:). BLOCKING."
	<cdecl: void* 'GciTsLogin' (void* void* void* int32 void* void* void* uint32 int32 void* void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsLogout: sess gsError: gsError [
	"Low level FFI call to logout using the Gci thread-safe library.
	BoolType GciTsLogout(void *sess, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:)."
	<cdecl: int32 'GciTsLogout' (void* void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsNbExecute: sess sourceString: sourceString sourceOop: sourceOop contextObject: contextObject symbolList: symbolList flags: flags envId: envId gsError: gsError [
	"BoolType GciTsNbExecute(void * sess, const char* sourceString, OopType sourceOop, OopType contextObject, OopType symbolList, int flags, uint16 envId, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:)."
	<cdecl: int32 'GciTsNbExecute' (void* void* uint64 uint64 uint64 int32 uint16 void*)>
	^ self externalCallFailed
]

{ #category : 'cuis ffi calls' }
GciThreadSafeInterface >> gciTsNbLogin: stnNrs hostUserId: hostUid hostPassword: hostPw hostPwIsEncrypted: hostPwEnc gemNrs: gemNrs gsUserId: gsUid gsPassword: gsPw loginFlags: lFlags haltOnErrorNum: haltNum loginPollSocket: socketPtr [
	"GciSession GciTsNbLogin(const char *StoneNameNrs, const char *HostUserId, const char *HostPassword, BoolType hostPwIsEncrypted, const char *GemServiceNrs, const char *gemstoneUsername, const char *gemstonePassword, unsigned int loginFlags, int haltOnErrNum, int *loginPollSocket)
	Starts the login in a thread of the library and returns at once. Unix only."
	<cdecl: void* 'GciTsNbLogin' (void* void* void* int32 void* void* void* uint32 int32 void*)>
	^ self externalCallFailed
]

{ #category : 'cuis ffi calls' }
GciThreadSafeInterface >> gciTsNbLoginFinished: sess executedSessInit: aBoolPtr gsError: gsError [
	"int GciTsNbLoginFinished(GciSession sess, BoolType *executedSessionInit, GciErrSType *err)
	0 = not finished, 1 = logged in, -1 = failed. Unix only."
	<cdecl: int32 'GciTsNbLoginFinished' (void* void* void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsNbLogout: sess gsError: gsError [
	"Non-blocking low level FFI call to logout using the Gci thread-safe library.
	Does not wait for a response from the gem.
	BoolType GciTsNbLogout(void *sess, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:)."
	<cdecl: int32 'GciTsNbLogout' (void* void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsNbPoll: sess timeoutMs: timeoutMs gsError: gsError [
	"int GciTsNbPoll(void * sess, int timeoutMs, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:)."
	<cdecl: int32 'GciTsNbPoll' (void* int32 void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsNbResult: sess gsError: gsError [
	"OopType GciTsNbResult(void * sess, GciErrSType *gsError)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:)."
	<cdecl: uint64 'GciTsNbResult' (void* void*)>
	^ self externalCallFailed
]

{ #category : 'cuis ffi calls' }
GciThreadSafeInterface >> gciTsReleaseObjs: sess oops: buf count: count gsError: gsError [
	"BoolType GciTsReleaseObjs(GciSession sess, OopType *buf, int count, GciErrSType *err)"
	<cdecl: int32 'GciTsReleaseObjs' (void* void* int32 void*)>
	^ self externalCallFailed
]

{ #category : 'ffi calls' }
GciThreadSafeInterface >> gciTsVersion: buffer bufferSize: bufSize [
	"Low level FFI call to logout using the Gci thread-safe library.
	uint32 GciTsVersion(char *buffer, size_t bufSize)
	Cuis: <cdecl:> pragma (Pharo: ffiCall:)."
	<cdecl: uint32 'GciTsVersion' (void* uint64)>
	^ self externalCallFailed
]

{ #category : 'version strings' }
GciThreadSafeInterface >> gciVersionString [

|tracker result resultBuffer bufSize|

bufSize := 128.
tracker := GsMemoryTracker new.
resultBuffer := tracker add: (GsExternalByteString newWithNull: bufSize).

"Result is the GciProduct type, which is always 3 (not interesting)."
self ffiDo:[ self gciTsVersion: resultBuffer getHandle bufferSize: bufSize ].
"Save result string so we can free the buffer on the C heap"
result := resultBuffer asByteString .
tracker freeAll.
^ result


]

{ #category : 'version strings' }
GciThreadSafeInterface >> gciVersionStringShort [

"Answer the short GCI client version string, for example: '3.7.1' "
^ (ReadStream on: self gciVersionString) upTo: Character space

]

{ #category : 'remote execution (nonblocking)' }
GciThreadSafeInterface >> getNbCallStatusWithMaxDelay: delayMs [

"Check for completion of a nonblocking call. Block for delayMs to wait for the call to complete. If delayMs is -1, block forever until the call completes. Answer true if the nonblocking call completed or false if it has not. Otherwise raise an exception inindicating the session has been terminated.
Cuis: GciTsNbPoll is called with 0 (do not block) and the waiting is done in Smalltalk Delays of 1 to 20 ms,
so other Cuis processes keep running; Pharo passes delayMs to GciTsNbPoll, which blocks the VM."

|tracker  result  gsError t0 wait|
tracker := GsMemoryTracker new.
gsError := tracker add: GciErrSType externalNew .
t0 := Time localMillisecondClock.
wait := 1.
[ result := self ffiDo:[ self gciTsNbPoll: session timeoutMs: 0 gsError: gsError getHandle ].
  result == 0 and: [ delayMs < 0 or: [ Time localMillisecondClock - t0 < delayMs ] ] ]
	whileTrue: [ (Delay forMilliseconds: wait) wait. wait := wait * 2 min: 20 ].
result == -1
	ifTrue:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
tracker freeAll.
gsError := nil. "Get freed C memory off the stack"
result == 1 ifTrue:[ ^ true ].
result == 0 ifTrue:[ ^ false ].
"Should not be here!"
^ self error: ('Unexpected result from gciTsNbPoll call: ', result asString)
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> hasLiveSession [
	"Logged in, and the session was not logged out by my GsSessionGuard (which nulls the handle: I am then only
	waiting to be collected)."
	^ session notNil and: [ session isNull not ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> isInCall [
	"Is a non-blocking call in progress on the session (inCall: from #executeStringNb: to its result, and around
	every wait, #call:)? GciTsCallInProgress does not tell: measured with 3.7.6, it answers 0 while a call started by
	GciTsNbExecute is in progress."
	^ inCall == true
]

{ #category : 'testing' }
GciThreadSafeInterface >> isLoggedIn [
^ session ~~ nil
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> isNonBlocking [
	^ nonBlocking == true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> isProbingNetldi [
	^ probeNetldi == true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> nonBlocking: aBoolean [
	"false (the default): #executeString: and #executeStringAndFetchResult... block the VM, as in PharoGemStoneFFI.
	true: they run as non-blocking calls (GciTsNbExecute, #waitForNbResult, #timeout), and on Unix the login is
	GciTsNbLogin within the deadline. See the class comment."
	(aBoolean == true or: [ aBoolean == false ]) ifFalse: [ ^ self error: 'nonBlocking: true or false' ].
	nonBlocking := aBoolean
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> probeNetldi: aBoolean [
	"false (the default): the login is the blocking GciTsLogin, as in PharoGemStoneFFI. true: the NetLDI of the gem
	NRS is probed over TCP within the deadline before a blocking GciTsLogin (#probeNetldiOf:)."
	(aBoolean == true or: [ aBoolean == false ]) ifFalse: [ ^ self error: 'probeNetldi: true or false' ].
	probeNetldi := aBoolean
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> keepErrorContext [
	^ keepErrorContext == true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> keepErrorContext: aBoolean [
	"false (default): on an error the suspended GsProcess is discarded (GciTsClearStack) and the error's OOPs released.
	true: they stay in the gem, for an extension package to keep (#suspendProcessOf:, a hook);
	the GciError's #suspension answers it."
	keepErrorContext := aBoolean
]

{ #category : 'Login' }
GciThreadSafeInterface >> loginWithHostUserId: hostId hostPassword: hostPw gsUserId: gsUserId gsPassword: gsPw sessionParameters: parms [

"Cuis: the blocking GciTsLogin below, as in Pharo. With #nonBlocking on Unix, the non-blocking
#nbLoginWithHostUserId:hostPassword:gsUserId:gsPassword:sessionParameters: instead, within the deadline
(#timeout, 60 s when nil). With #probeNetldi, before the blocking GciTsLogin, the NetLDI of the gem NRS is
probed over TCP within the deadline (#probeNetldiOf:); GciTsLogin still blocks the VM if that NetLDI accepts the
connection and does not answer. exBoolPtr is a ByteArray (Pharo: FFIInt32 newBuffer); the handles of the
strings are passed (the callouts take void*); once logged in, #guardSession."
|exStnNrs exHostId exHostPw exHostPwEnc exGemNrs exGsUid exGsPw exLoginFlags exHaltOnErrNum exBoolPtr gsError result tracker|
"This is ugly smalltalk code, but then again, calling an 11 arg fuction using the FFI is ugly business!"
self assertNotLoggedIn .
(self isNonBlocking and: [ self class supportsNbLogin ]) ifTrue: [
	^ self nbLoginWithHostUserId: hostId hostPassword: hostPw gsUserId: gsUserId gsPassword: gsPw sessionParameters: parms ].
self isProbingNetldi ifTrue: [ self probeNetldiOf: parms ].

"Keep track of all malloced memory with this object."
tracker := GsMemoryTracker new.

"Convert all login string args to external addresses or NULL if empty. tracker remembers the object if it's not null"
exStnNrs := self convertStringToExternalArgOrNull: parms stoneNrs memoryTracker: tracker.
exHostId := self convertStringToExternalArgOrNull: hostId memoryTracker: tracker.
exHostPw := self convertStringToExternalArgOrNull: hostPw memoryTracker: tracker.
exHostPwEnc := 0.
exGemNrs := self convertStringToExternalArgOrNull: parms gemNrs memoryTracker: tracker.
exGsUid := self convertStringToExternalArgOrNull: gsUserId memoryTracker: tracker.
exGsPw := self convertStringToExternalArgOrNull: gsPw memoryTracker: tracker.
exLoginFlags := 0.
exHaltOnErrNum := 0.
exBoolPtr := ByteArray new: 4 .
gsError := tracker add: GciErrSType externalNew .
"result is a GsSession (void *)"
result := self ffiDo:[self gciTsLoginToStone: exStnNrs getHandle
		hostUserId: exHostId  getHandle
		hostPassword: exHostPw  getHandle
		hostPwIsEncrypted: exHostPwEnc
		gemNrs: exGemNrs  getHandle
		gsUserId: exGsUid getHandle
		 gsPassword: exGsPw getHandle
		 loginFlags: exLoginFlags
		 haltOnErrorNum: exHaltOnErrNum
		 executedSessInit: exBoolPtr
		 err: gsError getHandle ].
result isNull ifTrue:[ ^ GciError newForError: gsError tracker: tracker interface: self ].
session := result.
self guardSession.
tracker freeAll.
^ true


]

{ #category : 'Login' }
GciThreadSafeInterface >> logout [

"Logout the session. Raise an error if the session is not logged in or GsTsLogout returns an error. Return true on success."
^self logoutNoError: false

]

{ #category : 'Login' }
GciThreadSafeInterface >> logoutNbNoError [

"Logout the session and do not wait for a response from the gem.
Cuis: gsError getHandle; #forgetSession, inside the FFI mutex with the logout, so that no other process (of an
extension package, say) can make a GCI call with the freed GciSession in between."
| tracker gsError |
self isLoggedIn ifFalse:[
	^ true
].

tracker := GsMemoryTracker new.
gsError := tracker add: GciErrSType externalNew .
self ffiDo:[ self gciTsNbLogout: session gsError: gsError getHandle. self forgetSession ].
tracker freeAll.
^true

]

{ #category : 'Login' }
GciThreadSafeInterface >> logoutNoError [
"Same as logout except that errors are ignored. Returns true."
^self logoutNoError: true

]

{ #category : 'Login' }
GciThreadSafeInterface >> logoutNoError: noError [

"Logout the session. If noError is true, then errors are ignored and no exceptions are raised.
If noError is false, raise an exception if the session is already logged out or if the FFI call returns
anything but 1.
Cuis: gsError getHandle; #forgetSession, inside the FFI mutex with the logout (see #logoutNbNoError)."
| result tracker gsError |
self isLoggedIn ifFalse:[
	^  noError ifTrue:[ true ] ifFalse:[ self error: 'session is not logged in' ].
].

tracker := GsMemoryTracker new.
gsError := tracker add: GciErrSType externalNew .
result := self ffiDo:[ | r | r := self gciTsLogout: session gsError: gsError getHandle. self forgetSession. r ].
((result == 1) or:[ noError]) ifTrue:[
	tracker freeAll.
	^true
].
"Got an error logging out"

result := GciError newForError:  gsError. "Build a coherent exception before freeing gsError"
[result signal: result message ] ensure:[ tracker freeAll ]

]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> nbLoginWithHostUserId: hostId hostPassword: hostPw gsUserId: gsUserId gsPassword: gsPw sessionParameters: parms [
	"Unix: GciTsNbLogin, then GciTsNbLoginFinished every 20 ms within the deadline. The strings stay in C memory
	until the login finishes (the library's login thread reads them after GciTsNbLogin returns); a login that passes
	the deadline is abandoned (#abandonLogin:tracker:)."
	| tracker args sockPtr s gsError executed t0 r limit |
	tracker := GsMemoryTracker new.
	args := { parms stoneNrs. hostId. hostPw. parms gemNrs. gsUserId. gsPw } collect: [ :each |
		self convertStringToExternalArgOrNull: each memoryTracker: tracker ].
	sockPtr := tracker add: (GsExternalByteString new: 8).
	s := self ffiDo: [ self gciTsNbLogin: (args at: 1) getHandle hostUserId: (args at: 2) getHandle hostPassword: (args at: 3) getHandle
		hostPwIsEncrypted: 0 gemNrs: (args at: 4) getHandle gsUserId: (args at: 5) getHandle gsPassword: (args at: 6) getHandle
		loginFlags: 0 haltOnErrorNum: 0 loginPollSocket: sockPtr getHandle ].
	(s isNil or: [ s isNull ]) ifTrue: [
		tracker freeAll.
		^ GciError signalClientError: 'GciTsNbLogin did not start (malloc or socketpair failed)' interface: self ].
	gsError := GciErrSType externalNew.
	executed := ByteArray new: 4.
	limit := (timeout ifNil: [ self class defaultLoginTimeout ]) * 1000.
	t0 := Time localMillisecondClock.
	[ r := self ffiDo: [ self gciTsNbLoginFinished: s executedSessInit: executed gsError: gsError getHandle ].
	  r = 0 and: [ Time localMillisecondClock - t0 < limit ] ] whileTrue: [ (Delay forMilliseconds: 20) wait ].
	r = 0 ifTrue: [
		gsError free.
		self abandonLogin: s tracker: tracker.
		^ GciError signalClientError: 'login: no answer within ' , (limit // 1000) printString , ' s' interface: self ].
	tracker freeAll.
	r = 1 ifFalse: [ ^ GciError newForError: gsError tracker: (GsMemoryTracker new add: gsError; yourself) interface: self ].
	gsError free.
	session := s.
	self guardSession.
	^ true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> prepareError: aGciError [
	"Called before a GciError of this session is signaled; the error is a value and stays one. Three cases:
	- fatal: the session is gone (#forgetSession).
	- #keepErrorContext: the GsProcess suspended at the error and the error's OOPs stay in the gem, kept by
	  an extension package (#suspendProcessOf:, a hook); without one
	  they just stay, as in PharoGemStoneFFI.
	- otherwise: the GsProcess is discarded (GciTsClearStack) and the error's OOPs released, except those the
	  program holds (#unheldOopsAmong:), so that errors do not pile up suspended processes in the gem."
	aGciError interface: self.
	aGciError isFatal ifTrue: [ ^ self forgetSession ].
	session ifNil: [ ^ self ].
	self keepErrorContext ifTrue: [
		(self respondsTo: #suspendProcessOf:) ifTrue: [ self suspendProcessOf: aGciError ].
		^ self ].
	[ aGciError hasContext ifTrue: [ self clearStackOf: aGciError context ].
	  self releaseOopsInGem: (self unheldOopsAmong: aGciError errorOops) ] on: Error do: [ :e | e return: nil ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> unheldOopsAmong: oops [
	"The OOPs among oops that the session does not hold for the program. The export set of the gem is a set: an
	error whose receiver, argument or exception object is an OOP the program holds (a raw OOP, or one an extension
	package keeps in properties at: #exportSet) did not add a second hold to it, so
	releasing it would release the program's (and the gem could reuse the OOP for another object). Those stay."
	| held |
	held := properties ifNotNil: [ :p | p at: #exportSet ifAbsent: [ nil ] ].
	held ifNil: [ ^ oops ].
	^ (oops reject: [ :oop | held includesKey: oop ]) asArray
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> probeNetldiOf: parms [
	"Windows (blocking GciTsLogin): connect to the NetLDI port of the gem NRS (the gem resource's host and netldi,
	where GciTsLogin connects first) within the deadline, so a wrong or dead host fails here instead of freezing
	the VM. Skipped when the NetLDI is a name (not a port number) or Network-Kernel is not loaded."
	| socketClass resolver res port address socket limit |
	socketClass := Smalltalk at: #Socket ifAbsent: [ ^ self ].
	resolver := Smalltalk at: #NetNameResolver ifAbsent: [ ^ self ].
	res := parms gemResource.
	(res netldi notNil and: [ res netldi notEmpty and: [ res netldi allSatisfy: [ :c | c isDigit ] ] ]) ifFalse: [ ^ self ].
	res host ifNil: [ ^ GciError signalClientError: 'login: the gem resource has no host' interface: self ].
	limit := timeout ifNil: [ self class defaultLoginTimeout ].
	port := res netldi asNumber.
	address := [ resolver addressForName: res host ] on: Error do: [ :e | e return: nil ].
	address ifNil: [ ^ GciError signalClientError: 'login: cannot resolve host ' , res host interface: self ].
	socket := socketClass newTCP.
	[ [ socket connectTo: address port: port waitForConnectionFor: limit ]
		on: Error
		do: [ :e | e return: (GciError signalClientError: 'login: no NetLDI at ' , res host , ':' , port printString , ' within ' , limit printString , ' s (' , e messageText asString , ')' interface: self) ] ]
			ensure: [ socket destroy ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> properties [
	"State kept here by packages that extend this class (see the class comment)."
	^ properties ifNil: [ properties := IdentityDictionary new ]
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> releaseOopsInGem: oops [
	"GciTsReleaseObjs on these OOPs (Integers)."
	| tracker gsError buf r |
	(oops isEmpty or: [ session isNil ]) ifTrue: [ ^ self ].
	tracker := GsMemoryTracker new.
	gsError := tracker add: GciErrSType externalNew.
	buf := ByteArray new: 8 * oops size.
	oops withIndexDo: [ :oop :i | buf uint64At: 8 * (i - 1) + 1 put: oop ].
	r := self ffiDo: [ self gciTsReleaseObjs: session oops: buf count: oops size gsError: gsError getHandle ].
	r = 1 ifFalse: [ ^ GciError newForError: gsError tracker: tracker interface: self ].
	tracker freeAll
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> session [
	"The GciSession handle (an ExternalAddress), or nil."
	^ session
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> softBreak [
	"GciTsBreak(sess, FALSE): the gem signals error 6003 in the code it runs."
	| gsError |
	session ifNil: [ ^ self ].
	gsError := GciErrSType externalNew.
	[ self ffiDo: [ self gciTsBreak: session hard: 0 gsError: gsError getHandle ] ] ensure: [ gsError free ]
]

{ #category : 'remote execution (nonblocking)' }
GciThreadSafeInterface >> startWaitForResultThread [

[ | done delay |
	delay := Delay forSeconds: 1.
	done := false.
	[ done ] whileFalse:[
	(self getNbCallStatusWithMaxDelay: 0) "Poll socket without blocking"
		ifTrue:[ self blockAndFetchNbResult. "Fetch result or raise error"
					done := true. ]
		ifFalse:[ delay wait].
	].
] fork .
^ true
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> timeout [
	"Seconds of deadline for each wait in Smalltalk (#waitForNbResult; nil: no deadline) and for the login when
	#nonBlocking or probeNetldi (nil: 60). See the class comment."
	^ timeout
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> timeout: seconds [
	(seconds isNil or: [ seconds isNumber and: [ seconds > 0 ] ]) ifFalse: [ ^ self error: 'timeout: nil or a number of seconds > 0' ].
	timeout := seconds
]

{ #category : 'cuis extensions' }
GciThreadSafeInterface >> waitForNbResult [
	"Wait (in Delays) until the non-blocking call in progress has its result. With #timeout: when it passes, a soft
	break (the call then answers GemStone error 6003, which the caller signals as a GciError); if the gem does not
	answer within 5 more seconds, the session is dropped (GciTsNbLogout) and a GciError signaled."
	^ self call: [
		timeout isNil
			ifTrue: [ self getNbCallStatusWithMaxDelay: -1 ]
			ifFalse: [
				(self getNbCallStatusWithMaxDelay: timeout * 1000) ifFalse: [
					self softBreak.
					(self getNbCallStatusWithMaxDelay: 5000) ifFalse: [
						self logoutNbNoError.
						GciError signalClientError: 'no answer within ' , timeout printString , ' s, nor 5 s after a soft break: session dropped (GciTsNbLogout)' interface: self ] ] ] ]
]
