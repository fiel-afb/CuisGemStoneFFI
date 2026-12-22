"
The type of Exception raised by the GCI in Pharo.


Instance Variables
	fatal:			<Boolean> - true if the session was termianted, otherwise false.
	message:		<ByteString> - error message from GemStone.
	number:		<SmallInteger> - GemStone error number.
	reason:		<ByteString> - additional information about the error. Maybe empty or nil.

Cuis: I am a value, as in Pharo: what the GciErrSType said, copied before the struct is freed (it is freed
before the handler runs), and nothing else. Also kept from the struct: category, context (the OOP of the
GsProcess suspended at the error, or OOP_NIL), exceptionObj and arguments (the first argCount args). They are
Integers and nothing more: I do not hold those objects in the export set, I cannot act on them, and whoever
keeps me (a log, a collection, an ensure:) keeps no session, no transaction and no suspended process. What
to do with the suspended process is the session's business, before I am signaled (GciThreadSafeInterface>>
prepareError:): discard it (the default), or keep it for an extension package
(keepErrorContext: true; then #suspension, an extension, answers that object while it lives). interface is
the GciThreadSafeInterface of the session the error came from, for reading only. A client-side failure of the
Cuis port (a deadline, a NetLDI that cannot be reached) is a GciError with number nil (#isGemStoneError).
#fatal holds the byte of the struct (0 or 1), as in Pharo; #isFatal is the Boolean.
"
Class {
	#name : 'GciError',
	#superclass : 'Error',
	#instVars : [
		'number',
		'fatal',
		'message',
		'reason',
		'category',
		'context',
		'exceptionObj',
		'arguments',
		'interface'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'cuis extensions' }
GciError class >> compileErrorNumber [
	"COMPILER_ERR_STDB, GemStone error 1001"
	^ 1001
]

{ #category : 'signalling' }
GciError class >> newForError: aGciErrSType [

"Cuis: also category, context, exceptionObj and arguments."
| ex |
ex :=self new .
ex	fatal: aGciErrSType fatal ;
	number: aGciErrSType number ;
	reason: aGciErrSType reason ;
	message: aGciErrSType message.
ex setCategory: aGciErrSType category
	context: aGciErrSType context
	exceptionObj: aGciErrSType exceptionObj
	arguments: (aGciErrSType args first: ((aGciErrSType argCount max: 0) min: 10)).
^ ex
]

{ #category : 'signalling' }
GciError class >> newForError: aGciErrSType tracker: aMemoryTracker [
"Build an exception for an GemStone FFI call using the error in aGciErrSType .
Then release the C heap memory before raising the exception."
| result |
result := self newForError: aGciErrSType .
"aMemoryTracker freeAll." "Now that we're done with aGciErrSType, free meemory."
[result signal: result message ] ensure:[ aMemoryTracker freeAll ].

]

{ #category : 'cuis extensions' }
GciError class >> newForError: aGciErrSType tracker: aMemoryTracker interface: aGciInterface [
	"As #newForError:tracker:, but the struct is freed first (the error is a copy of it) and the interface decides
	about the GsProcess left suspended at the error before the error is signaled (GciThreadSafeInterface>>
	prepareError:: discard it, or keep it for an extension package)."
	| result |
	result := self newForError: aGciErrSType .
	aMemoryTracker freeAll.
	aGciInterface prepareError: result.
	^ result signal: result message
]

{ #category : 'signalling' }
GciError class >> signalFrom: aGciErrSType [

| ex |
ex :=self new .
ex	fatal: aGciErrSType fatal ;
	number: aGciErrSType number ;
	reason: aGciErrSType reason ;
	message: aGciErrSType message.
^ ex signal:  ex message
]

{ #category : 'cuis extensions' }
GciError class >> signalClientError: aString interface: aGciInterface [
	"A failure on the client side (number nil): a deadline, a NetLDI that cannot be reached, a bad argument."
	^ self new message: aString; interface: aGciInterface; signal: aString
]

{ #category : 'cuis extensions' }
GciError class >> softBreakErrorNumber [
	"RT_ERR_SOFT_BREAK, GemStone error 6003: what GciTsBreak(sess, FALSE) raises in the gem"
	^ 6003
]

{ #category : 'cuis extensions' }
GciError >> arguments [
	"The OOPs of the error arguments."
	^ arguments ifNil: [ #() ]
]

{ #category : 'cuis extensions' }
GciError >> category [
	"OOP of the error dictionary."
	^ category
]

{ #category : 'cuis extensions' }
GciError >> context [
	"OOP of the GsProcess suspended at the error, or OOP_NIL (20)."
	^ context
]

{ #category : 'cuis extensions' }
GciError >> errorOops [
	"The OOPs the GCI named in the error (context, exceptionObj and arguments), without specials, OOP_NIL and
	OOP_ILLEGAL: Integers. Whether they are still in the export set is the session's business (prepareError:)."
	^ (({ context. exceptionObj } , self arguments) reject: [ :oop |
		oop isNil or: [ oop = 0 or: [ (oop bitAnd: 6) ~= 0 or: [ oop = GciInterface oopNil or: [ oop = GciInterface oopIllegal ] ] ] ] ]) asArray
]

{ #category : 'cuis extensions' }
GciError >> exceptionObj [
	"OOP of the GemStone exception, or OOP_NIL (20)."
	^ exceptionObj
]

{ #category : 'accessing' }
GciError >> fatal [
	^ fatal
]

{ #category : 'accessing' }
GciError >> fatal: anObject [
	fatal := anObject
]

{ #category : 'cuis extensions' }
GciError >> hasContext [
	"Did the error leave a GsProcess suspended in the gem?"
	^ context notNil and: [ context ~= GciInterface oopNil and: [ context ~= GciInterface oopIllegal and: [ context ~= 0 ] ] ]
]

{ #category : 'cuis extensions' }
GciError >> interface [
	"The GciThreadSafeInterface of the session the error came from (nil if unknown). For reading: I am a value, not
	a handle on the session."
	^ interface
]

{ #category : 'cuis extensions' }
GciError >> interface: aGciInterface [
	interface := aGciInterface
]

{ #category : 'cuis extensions' }
GciError >> isCompileError [
	^ number = self class compileErrorNumber
]

{ #category : 'cuis extensions' }
GciError >> isFatal [
	"The GCI marked the error fatal: the session is gone."
	^ fatal notNil and: [ fatal ~= 0 and: [ fatal ~= false ] ]
]

{ #category : 'cuis extensions' }
GciError >> isGemStoneError [
	"Reported by GemStone (a GciErrSType), as opposed to a client-side failure."
	^ number notNil
]

{ #category : 'cuis extensions' }
GciError >> isSoftBreak [
	^ number = self class softBreakErrorNumber
]

{ #category : 'accessing' }
GciError >> message [
	^ message
]

{ #category : 'accessing' }
GciError >> message: anObject [
	message := anObject
]

{ #category : 'accessing' }
GciError >> number [
	^ number
]

{ #category : 'accessing' }
GciError >> number: anObject [
	number := anObject
]

{ #category : 'accessing' }
GciError >> reason [
	^ reason
]

{ #category : 'accessing' }
GciError >> reason: anObject [
	reason := anObject
]

{ #category : 'cuis extensions' }
GciError >> setCategory: categoryOop context: contextOop exceptionObj: exceptionOop arguments: argOops [
	category := categoryOop.
	context := contextOop.
	exceptionObj := exceptionOop.
	arguments := argOops asArray
]
