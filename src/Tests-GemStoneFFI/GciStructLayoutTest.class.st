"
Tests of the layout of the GCI structures (GciStructLayout, GciErrSType, GciTsObjInfo), of the check of the client
library's version (GciThreadSafeInterface class>>checkStructLayoutsForVersion:, #checkClientLibrary, GsVersionError)
of the decoding of error texts, and of GciInterface class>>addLibraryPathToSystemPath: (run it with OSProcess
loaded too). No login; #testClientLibraryOfAnotherVersionIsRefused loads the client library
of the configuration (GemStoneFFITestCase).

The oracle of the layouts is gci.ht and gcits.ht of GemStone 3.7.6 (x86-64): the offsets that 0.3.0 had written by
hand, 0/8/16/24/104/108/112/113/1138 and sizeof 2168 for GciErrSType, 0/8/16/24/28/32/34 and 40 for GciTsObjInfo.
"
Class {
	#name : 'GciStructLayoutTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'private' }
GciStructLayoutTest >> layoutOf: anArray [
	^ GciStructLayout fieldsDesc: anArray
]

{ #category : 'cuis extensions' }
GciStructLayoutTest >> needsStone [
	^ false
]

{ #category : 'tests' }
GciStructLayoutTest >> testAlignmentRules [
	| l |
	l := self layoutOf: #((uint8 a) (uint64 b)).
	self assert: (l offsetOf: #b) equals: 8.
	self assert: l byteSize equals: 16.
	self assert: l alignment equals: 8.
	self assert: l cuisFields equals: #((#a 'uint8') (nil 'uint8' 7) (#b 'uint64')).
	l := self layoutOf: #((uint64 a) (uint8 b)).
	self assert: l byteSize equals: 16.
	self assert: l cuisFields equals: #((#a 'uint64') (#b 'uint8') (nil 'uint8' 7)).
	l := self layoutOf: #((uint16 a) (uint8 b)).
	self assert: l byteSize equals: 4.
	self assert: l alignment equals: 2.
	l := self layoutOf: #((uint8 a) (uint32 b) (uint8 c)).
	self assert: (l offsetOf: #b) equals: 4.
	self assert: (l offsetOf: #c) equals: 8.
	self assert: l byteSize equals: 12.
	l := self layoutOf: #((char a 3)).
	self assert: l byteSize equals: 3.
	self assert: l alignment equals: 1.
	l := self layoutOf: #((uint8 a) (OopTypeArray10 b) (int c) (short d)).
	self assert: (l offsetOf: #b) equals: 8.
	self assert: (l sizeOf: #b) equals: 80.
	self assert: (l countOf: #b) equals: 10.
	self assert: (l offsetOf: #c) equals: 88.
	self assert: (l offsetOf: #d) equals: 92.
	self assert: l byteSize equals: 96
]

{ #category : 'tests' }
GciStructLayoutTest >> testClientLibraryOfAnotherVersionIsRefused [
	"An interface made for 3.7.5 on the library of the configuration (which reports its own version) is refused."
	| version path gci err |
	GciInterface libraryDirectoryIsSet ifFalse: [ ^ self skip: 'no library directory in the configuration' ].
	version := self class gsVersion.
	gci := GciThreadSafeInterface newForGsVersion: version.
	self assert: gci gciVersionStringShort equals: version.
	path := gci gsLibraryPath.
	gci := GciThreadSafeInterface new gsVersionString: '3.7.5'; gsLibraryPath: path; yourself.
	err := [ gci checkClientLibrary. nil ] on: GsVersionError do: [ :e | e return: e ].
	self assert: err notNil.
	self assert: err isClient.
	self assert: err requiredVersion equals: '3.7.5'.
	self assert: err actualVersion equals: version.
	self assert: (err messageText includesSubString: 'Required version: 3.7.5')
]

{ #category : 'tests' }
GciStructLayoutTest >> testErrSTypeLayoutIsThatOfGciHt376 [
	| l e |
	l := GciErrSType layout.
	self assert: (#(category context exceptionObj args number argCount fatal message reason) collect: [ :n | l offsetOf: n ])
		equals: #(0 8 16 24 104 108 112 113 1138).
	self assert: l byteSize equals: 2168.
	self assert: l alignment equals: 8.
	self assert: GciErrSType byteSize equals: 2168.
	"the accessors use those offsets"
	e := GciErrSType externalNew.
	[ e number: 2710; argCount: 3; fatal: 1; category: 16r1234; args: #(7 8).
	  self assert: (e getHandle signedLongAt: 105) equals: 2710.
	  self assert: (e getHandle signedLongAt: 109) equals: 3.
	  self assert: (e getHandle unsignedByteAt: 113) equals: 1.
	  self assert: (e getHandle unsignedLongLongAt: 1) equals: 16r1234.
	  self assert: (e getHandle unsignedLongLongAt: 25 + 8) equals: 8.
	  e message: 'abc'.
	  self assert: (e getHandle unsignedByteAt: 114) equals: 97.
	  e reason: 'r'.
	  self assert: (e getHandle unsignedByteAt: 1139) equals: 114.
	  self assert: e message equals: 'abc'.
	  self assert: e reason equals: 'r' ] ensure: [ e free ]
]

{ #category : 'tests' }
GciStructLayoutTest >> testErrorTextCutInsideACharacter [
	"#stringFromBytes: drops an incomplete UTF-8 sequence at the end (a text cut at 1024 bytes) and keeps a complete one."
	| two three four |
	two := ('ab' , (String with: (Character codePoint: 233))) asUtf8Bytes.
	self assert: (GciErrSType stringFromBytes: two) equals: 'ab' , (String with: (Character codePoint: 233)).
	self assert: (GciErrSType stringFromBytes: (two copyFrom: 1 to: 3)) equals: 'ab'.
	three := ('a' , (UnicodeString with: (Character codePoint: 16r20AC))) asUtf8Bytes.
	self assert: three size equals: 4.
	1 to: 2 do: [ :k | self assert: (GciErrSType stringFromBytes: (three copyFrom: 1 to: 4 - k)) equals: 'a' ].
	four := ('a' , (UnicodeString with: (Character codePoint: 16r1F600))) asUtf8Bytes.
	self assert: four size equals: 5.
	1 to: 3 do: [ :k | self assert: (GciErrSType stringFromBytes: (four copyFrom: 1 to: 5 - k)) equals: 'a' ].
	self assert: (GciErrSType stringFromBytes: four) last codePoint equals: 16r1F600.
	self assert: (GciErrSType stringFromBytes: #[97 98 99]) equals: 'abc'
]

{ #category : 'tests' }
GciStructLayoutTest >> testKnownVersions [
	"The range of knownStructSizes for 3.7: the headers read are those of 3.7.6, and the sizes are taken for every
	3.7.x from GsSession minGsVersionString (3.7.1) on (an assumption, written in knownStructSizes; the library
	cannot tell its sizes). Below that, GsVersionError."
	| err |
	self assert: (GciThreadSafeInterface checkStructLayoutsForVersion: '3.7.6').
	self assert: (GciThreadSafeInterface checkStructLayoutsForVersion: '3.7.1').
	self assert: (GciThreadSafeInterface checkStructLayoutsForVersion: '3.7.99').
	err := [ GciThreadSafeInterface checkStructLayoutsForVersion: '3.7.0'. nil ] on: GsVersionError do: [ :e | e return: e ].
	self assert: err notNil.
	self assert: err actualVersion equals: '3.7.0'.
	self assert: err requiredVersion equals: GsSession minGsVersionString.
	self assert: (GciThreadSafeInterface version: '3.7.0' isOlderThan: '3.7.1').
	self deny: (GciThreadSafeInterface version: '3.7.10' isOlderThan: '3.7.9').
	self deny: (GciThreadSafeInterface version: '3.7.1' isOlderThan: '3.7.1')
]

{ #category : 'tests' }
GciStructLayoutTest >> testObjInfoLayoutIsThatOfGcitsHt376 [
	| l |
	l := GciTsObjInfo layout.
	self assert: (#(objId objClass objSize namedSize access objectSecurityPolicyId _bits) collect: [ :n | l offsetOf: n ])
		equals: #(0 8 16 24 28 32 34).
	self assert: l byteSize equals: 40.
	self assert: GciTsObjInfo byteSize equals: 40
]

{ #category : 'tests' }
GciStructLayoutTest >> testRefusesWhatItCannotLayOut [
	self should: [ self layoutOf: #((longdouble a)) ] raise: Error.
	self should: [ self layoutOf: #((int32 a 0)) ] raise: Error.
	self should: [ self layoutOf: #((OopTypeArray10 a 2)) ] raise: Error.
	self should: [ self layoutOf: #((int32 a) (int32 a)) ] raise: Error.
	self should: [ self layoutOf: #((int32)) ] raise: Error
]

{ #category : 'tests' }
GciStructLayoutTest >> testSizeMismatchIsGsVersionError [
	"A version whose sizeof() is not the one the layout gives: GsLayoutError (a GsVersionError), naming both sizes."
	| err |
	GciThreadSafeInterface knownStructSizes at: '9.9' put: (Dictionary new at: #GciErrSType put: 2160; at: #GciTsObjInfo put: 40; yourself).
	[ err := [ GciThreadSafeInterface checkStructLayoutsForVersion: '9.9.1'. nil ] on: GsVersionError do: [ :e | e return: e ] ]
		ensure: [ GciThreadSafeInterface knownStructSizes removeKey: '9.9' ].
	self assert: err notNil.
	self assert: err class == GsLayoutError.
	self assert: err isClient isNil.
	self assert: (err messageText includesSubString: '2168').
	self assert: (err messageText includesSubString: '2160').
	self assert: (err messageText includesSubString: 'GciErrSType').
	self deny: (GciThreadSafeInterface knownStructSizes includesKey: '9.9')
]

{ #category : 'tests' }
GciStructLayoutTest >> testUnknownVersionIsGsVersionError [
	"No guess: a version whose headers were not checked is refused (GsLayoutError, a GsVersionError)."
	| err |
	err := [ GciThreadSafeInterface checkStructLayoutsForVersion: '3.8.0'. nil ] on: GsVersionError do: [ :e | e return: e ].
	self assert: err notNil.
	self assert: err class == GsLayoutError.
	self assert: err isClient isNil.
	self assert: err actualVersion equals: '3.8.0'.
	self assert: (err messageText includesSubString: '3.8.0').
	self assert: (err messageText includesSubString: 'known: 3.7').
	self should: [ GciThreadSafeInterface checkStructLayoutsForVersion: '3' ] raise: GsVersionError.
	self should: [ GciThreadSafeInterface checkStructLayoutsForVersion: '3.6.8' ] raise: GsVersionError
]

{ #category : 'tests' }
GciStructLayoutTest >> testAddLibraryPathToSystemPathIsHarmless [
	"With or without OSProcess loaded, adding the library directory to PATH does not fail: on Windows the OSProcess
	accessor cannot write the environment, and then nothing is done (the library is loaded by its full path)."
	self assert: (GciInterface addLibraryPathToSystemPath: 'C:\cgs-nowhere') == GciInterface
]
