"
Cuis: a GsVersionError whose fault is this package, not the client library or the gem: GemStoneFFI has no layout of
the GCI structures for the library's version (#signalNoStructLayoutsFor:known:), or the layout it computes from a
fieldsDesc does not have the sizeof() written down for that version (#signalStruct:size:expected:version:). The
fix is in the image (GciThreadSafeInterface class>>knownStructSizes, the fieldsDesc of the structure), so
#isClient is nil: neither client nor server. Raised by GciThreadSafeInterface class>>checkStructLayoutsForVersion:,
before any session exists; a handler on GsVersionError catches me.
"
Class {
	#name : 'GsLayoutError',
	#superclass : 'GsVersionError',
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'signalling' }
GsLayoutError class >> signalNoStructLayoutsFor: aVersionString known: knownVersions [
	"The client library is a version whose C structures GemStoneFFI has not been checked against. The structures
	have changed only between major versions so far (3.6 to 3.7); that is observed, not promised by GemTalk."
	| inst |
	inst := self new.
	^ inst
		actualVersion: aVersionString asString;
		requiredVersion: (knownVersions inject: '' into: [ :a :v | a isEmpty ifTrue: [ v ] ifFalse: [ a , ', ' , v ] ]);
		signal: 'GemStoneFFI has no layout of the GCI structures (GciErrSType, GciTsObjInfo) for GemStone ' , aVersionString asString ,
			' (known: ' , inst requiredVersion , '). They have changed only between major versions so far; read gci.ht and gcits.ht of that version and add it to GciThreadSafeInterface class>>knownStructSizes.'
]

{ #category : 'signalling' }
GsLayoutError class >> signalStruct: aClassName size: computed expected: expected version: aVersionString [
	"The layout GemStoneFFI computes for a structure does not have the sizeof() of the C headers of that version."
	^ self new
		actualVersion: aVersionString asString;
		requiredVersion: aVersionString asString;
		signal: aClassName , ': the layout computed from fieldsDesc has ' , computed printString , ' bytes; sizeof(' , aClassName ,
			') in GemStone ' , aVersionString asString , ' is ' , expected printString , '. The structure changed: fix ' , aClassName , ' class>>fieldsDesc.'
]
