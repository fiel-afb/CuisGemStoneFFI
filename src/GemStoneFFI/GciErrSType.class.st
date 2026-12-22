"
A representation the gci type GciErrSType C structure, used to return GemStone error information to Pharo.
Allocated on the C heap and must be freed.

Cuis: an ExternalStructure (Pharo: FFIStructure). The members are described in #fieldsDesc, as in Pharo; the
offsets and the size come from GciStructLayout, which applies the C alignment rules (UFFI does the same in
Pharo). The Cuis structure compiler does not align, so #fields is the Cuis spec that GciStructLayout writes, with
the padding spelled out. The OFFSET_ class variables are those offsets, 1-based, set in #initialize.
GciThreadSafeInterface class>>checkStructLayoutsForVersion: compares #byteSize with the sizeof() known for the
version of the client library, and refuses a version it does not know. #externalNew answers zeroed memory.
"
Class {
	#name : 'GciErrSType',
	#superclass : 'ExternalStructure',
	#classVars : [
		'StructLayout',
		'OFFSET_ARGCOUNT',
		'OFFSET_ARGS',
		'OFFSET_CATEGORY',
		'OFFSET_CONTEXT',
		'OFFSET_EXCEPTIONOBJ',
		'OFFSET_FATAL',
		'OFFSET_MESSAGE',
		'OFFSET_NUMBER',
		'OFFSET_REASON'
	],
	#pools : [
		'GciTypes'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'cuis extensions' }
GciErrSType class >> externalNew [
	"Cuis: zeroed, so #number reads 0 when the GCI wrote no error."
	| s |
	s := super externalNew.
	1 to: self byteSize by: 8 do: [ :i | s getHandle uint64At: i put: 0 ].
	^ s
]

{ #category : 'ffi support' }
GciErrSType class >> fields [
	"Cuis: ExternalStructure>>fields, the spec that GciStructLayout derives from #fieldsDesc (padding written out)."
	^ self layout cuisFields
]

{ #category : 'field definition' }
GciErrSType class >> fieldsDesc [
	"Pharo: OopType category; OopType context; OopType exceptionObj; OopTypeArray10 args; int32 number;
	int32 argCount; uint8 fatal; CharArray1025 message; CharArray1025 reason;
	Cuis: the same members, as (type name) pairs; OopType, OopTypeArray10 and CharArray1025 are read from the
	pool GciTypes (gci.ht: GCI_MAX_ERR_ARGS = 10, GCI_ERR_STR_SIZE = GCI_ERR_reasonSize = 1024)."
	^ #(
	(OopType category)
	(OopType context)
	(OopType exceptionObj)
	(OopTypeArray10 args)
	(int32 number)
	(int32 argCount)
	(uint8 fatal)
	(CharArray1025 message)
	(CharArray1025 reason)
	)
]

{ #category : 'cuis extensions' }
GciErrSType class >> initialize [
	"GciErrSType initialize
	Cuis: the 1-based byte offsets of the members, from the layout of #fieldsDesc."
	StructLayout := nil.
	OFFSET_CATEGORY := self offsetOf: #category.
	OFFSET_CONTEXT := self offsetOf: #context.
	OFFSET_EXCEPTIONOBJ := self offsetOf: #exceptionObj.
	OFFSET_ARGS := self offsetOf: #args.
	OFFSET_NUMBER := self offsetOf: #number.
	OFFSET_ARGCOUNT := self offsetOf: #argCount.
	OFFSET_FATAL := self offsetOf: #fatal.
	OFFSET_MESSAGE := self offsetOf: #message.
	OFFSET_REASON := self offsetOf: #reason.
	self compileFields.
	self byteSize = self layout byteSize ifFalse: [
		self error: 'GciErrSType: the Cuis structure has ' , self byteSize printString , ' bytes, the layout ' , self layout byteSize printString ]
]

{ #category : 'cuis extensions' }
GciErrSType class >> layout [
	"The GciStructLayout of #fieldsDesc."
	^ StructLayout ifNil: [ StructLayout := GciStructLayout fieldsDesc: self fieldsDesc ]
]

{ #category : 'cuis extensions' }
GciErrSType class >> offsetOf: aName [
	"The 1-based offset of a member, as the accessors of ExternalAddress count."
	^ (self layout offsetOf: aName) + 1
]

{ #category : 'cuis extensions' }
GciErrSType class >> stringFromBytes: aByteArray [
	"Cuis: the text of message or reason. GemStone writes UTF-8; a text cut at 1024 bytes in the middle of a
	character loses the incomplete character; bytes that are not UTF-8 become one character each."
	| bytes n |
	bytes := aByteArray.
	n := bytes size.
	"drop an incomplete UTF-8 sequence at the end"
	[ n > 0 and: [ ((bytes at: n) bitAnd: 16rC0) = 16r80 ] ] whileTrue: [ n := n - 1 ].
	(n > 0 and: [ (bytes at: n) >= 16rC0 ]) ifTrue: [ | lead need |
		lead := bytes at: n.
		need := lead >= 16rF0 ifTrue: [ 4 ] ifFalse: [ lead >= 16rE0 ifTrue: [ 3 ] ifFalse: [ 2 ] ].
		bytes size - n + 1 < need ifTrue: [ bytes := bytes copyFrom: 1 to: n - 1 ] ].
	^ [ | s | s := UnicodeString fromUtf8Bytes: bytes. s size. s ]
		on: Error
		do: [ :e | e return: (String withAll: (bytes collect: [ :b | Character codePoint: b ])) ]
]

{ #category : 'accessing structure variables' }
GciErrSType >> argCount [
	"This method was automatically generated"
	^handle signedLongAt: OFFSET_ARGCOUNT
]

{ #category : 'accessing structure variables' }
GciErrSType >> argCount: anObject [
	"This method was automatically generated"
	handle signedLongAt: OFFSET_ARGCOUNT put: anObject
]

{ #category : 'accessing structure variables' }
GciErrSType >> args [
	"This method was automatically generated
	Cuis: an Array of the 10 OOPs (Pharo: an FFITypeArray)."
	^ (0 to: 9) collect: [ :i | handle unsignedLongLongAt: OFFSET_ARGS + (8 * i) ]
]

{ #category : 'accessing structure variables' }
GciErrSType >> args: anObject [
	"This method was automatically generated
	Cuis: from a collection of up to 10 OOPs."
	anObject withIndexDo: [ :oop :i | handle unsignedLongLongAt: OFFSET_ARGS + (8 * (i - 1)) put: oop ]
]

{ #category : 'accessing structure variables' }
GciErrSType >> category [
	"This method was automatically generated"
	^handle unsignedLongLongAt: OFFSET_CATEGORY
]

{ #category : 'accessing structure variables' }
GciErrSType >> category: anObject [
	"This method was automatically generated"
	handle unsignedLongLongAt: OFFSET_CATEGORY put: anObject
]

{ #category : 'accessing structure variables' }
GciErrSType >> context [
	"This method was automatically generated.
	Cuis: the OOP of the GsProcess the gem left suspended at the error (OOP_NIL when none, as for a compile error).
	The most dangerous field of the struct: holding it is holding a stack, a transaction and one of the stone's
	sessions. Who may hold it: GciThreadSafeInterface>>prepareError: discards it (GciTsClearStack) before the
	GciError is signaled, unless keepErrorContext; then an extension package may keep
	the suspended process, owned by the interface, and hold it (the exception never does: it carries the Integer only)."
	^handle unsignedLongLongAt: OFFSET_CONTEXT
]

{ #category : 'accessing structure variables' }
GciErrSType >> context: anObject [
	"This method was automatically generated"
	handle unsignedLongLongAt: OFFSET_CONTEXT put: anObject
]

{ #category : 'accessing structure variables' }
GciErrSType >> exceptionObj [
	"This method was automatically generated"
	^handle unsignedLongLongAt: OFFSET_EXCEPTIONOBJ
]

{ #category : 'accessing structure variables' }
GciErrSType >> exceptionObj: anObject [
	"This method was automatically generated"
	handle unsignedLongLongAt: OFFSET_EXCEPTIONOBJ put: anObject
]

{ #category : 'accessing structure variables' }
GciErrSType >> fatal [
	"This method was automatically generated"
	^handle unsignedByteAt: OFFSET_FATAL
]

{ #category : 'accessing structure variables' }
GciErrSType >> fatal: anObject [
	"This method was automatically generated"
	handle unsignedByteAt: OFFSET_FATAL put: anObject
]

{ #category : 'accessing structure variables' }
GciErrSType >> message [
	"This method was automatically generated
	Cuis: the bytes up to the NUL, as UTF-8 (#stringFromBytes:)."
	^ self class stringFromBytes: (handle bytesAt: OFFSET_MESSAGE maxLength: 1025 stopAtNullByte: true)

]

{ #category : 'accessing structure variables' }
GciErrSType >> message: anObject [
	"This method was automatically generated
	Cuis: the UTF-8 bytes of a string, NUL terminated, up to 1024."
	| bytes |
	bytes := anObject asString asUtf8Bytes.
	bytes := bytes copyFrom: 1 to: (bytes size min: 1024).
	bytes withIndexDo: [ :b :i | handle uint8At: OFFSET_MESSAGE + i - 1 put: b ].
	handle uint8At: OFFSET_MESSAGE + bytes size put: 0
]

{ #category : 'accessing structure variables' }
GciErrSType >> number [
	"This method was automatically generated"
	^handle signedLongAt: OFFSET_NUMBER
]

{ #category : 'accessing structure variables' }
GciErrSType >> number: anObject [
	"This method was automatically generated"
	handle signedLongAt: OFFSET_NUMBER put: anObject
]

{ #category : 'accessing structure variables' }
GciErrSType >> reason [
	"This method was automatically generated
	Cuis: the bytes up to the NUL, as UTF-8 (#stringFromBytes:)."
	^ self class stringFromBytes: (handle bytesAt: OFFSET_REASON maxLength: 1025 stopAtNullByte: true)
]

{ #category : 'accessing structure variables' }
GciErrSType >> reason: anObject [
	"This method was automatically generated
	Cuis: the UTF-8 bytes of a string, NUL terminated, up to 1024."
	| bytes |
	bytes := anObject asString asUtf8Bytes.
	bytes := bytes copyFrom: 1 to: (bytes size min: 1024).
	bytes withIndexDo: [ :b :i | handle uint8At: OFFSET_REASON + i - 1 put: b ].
	handle uint8At: OFFSET_REASON + bytes size put: 0
]
