"
A class used to represent a C null-terminated ASCII string. instances are allocated on the C heap and must be freed.

Cuis: the Cuis FFI has no FFIExternalArray, so I am an ExternalObject whose handle is an ExternalAddress from
ExternalAddress allocate:, with the protocol of an FFIExternalArray of char that this package uses: #at:,
#at:put: (Characters; also bytes, for the UTF-8 of the extensions), #size, #do:, #free, #getHandle. #null stands
for FFIExternalObject null. A NUL inside the string is refused by #newFromByteString: (the C string would end
there). #free writes zeros over the memory the image wrote into with #at:put: (a password, an NRS, source code:
they do not stay in freed C memory), and only over that: a buffer that only C wrote into (a result buffer of
#new: or #newWithNull:, freed by GsMemoryTracker>>freeAll after every call) is freed as it is, since the image
reads what it holds anyway. The wipe goes 8 bytes at a time (#uint64At:put:): Cuis 7.8 has no memset nor block
copy into an ExternalAddress (#bytesAt:length: itself reads byte by byte).
"
Class {
	#name : 'GsExternalByteString',
	#superclass : 'ExternalObject',
	#instVars : [
		'size',
		'wipeOnFree'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'instance creation' }
GsExternalByteString class >> new [

"Use new: or newWithNull:"
^self shouldNotImplement
]

{ #category : 'instance creation' }
GsExternalByteString class >> new: aSize [
"Create a new external C string object from aByteString. Caller must free the result.
Does NOT allocate an extra byte for the NULL character. Don't do that here, it breaks things!
Call newWithNull: if you want space for a NULL included in the size.
Cuis: ExternalAddress allocate: (Pharo: externalNewType: 'char' size:)."

^ self basicNew setHandle: (ExternalAddress allocate: (aSize max: 1)) size: aSize

]

{ #category : 'instance creation' }
GsExternalByteString class >> newFromByteString: aByteString [
"Create a new external C string object from aByteString. Caller must free the result.
Cuis: a NUL in aByteString is refused."
| sz result |
(aByteString includes: Character null) ifTrue: [ ^ self error: 'a string with a NUL cannot be passed as a C string' ].
sz := aByteString size.
result := self newWithNull: sz.
1 to: sz do:[:n| result at: n put: (aByteString at: n)].
result at: (sz + 1) put: Character null.
^result
]

{ #category : 'instance creation' }
GsExternalByteString class >> newWithNull: aSize [
"Create a new external C ByteString that has room for aSize bytes and a terminating NULL character. Caller must free the result."

^ self new: (aSize + 1)

]

{ #category : 'cuis extensions' }
GsExternalByteString class >> null [
	"Cuis: stands for FFIExternalObject null (its handle, nil, is passed as NULL)."
	^ self basicNew setHandle: nil size: 0
]

{ #category : 'converting' }
GsExternalByteString >> asByteArrayOfSize: aSize [
"Used to extract data from a C buffer into a ByteArray. aSize is the amount of valid data in the buffer and must be less than
or equal to the size of the C buffer (self size)
Cuis: read in one piece (bytesAt:length:)."
aSize > self size
	ifTrue:[ ^self error: ('Attempt to create a ByteArray larger than my size (', aSize asString , ' > ', self size asString, ')' ) ].
aSize = 0 ifTrue: [ ^ ByteArray new ].
^ handle bytesAt: 1 length: aSize

]

{ #category : 'converting' }
GsExternalByteString >> asByteString [

	"If I am null-terminated, answer a ByteString containing my bytes up to the first null.
	Otherwise, answer a ByteString with my full contents.
	This is done byte-wise and may well do the wrong thing for code points > 127.
	Cuis: a String (Cuis has no ByteString), read in one piece and cut at the first NUL."

	| bytes end |
	size = 0 ifTrue: [ ^ String new ].
	bytes := handle bytesAt: 1 length: size.
	end := bytes indexOf: 0.
	end = 0 ifTrue: [ end := size + 1 ].
	^ self stringFrom: bytes size: end - 1
]

{ #category : 'converting' }
GsExternalByteString >> asByteStringOfSize: requestedSize [

	"Answer a ByteString of the lesser size of my size or the given size,
	containing my bytes up to that size.
	This is done byte-wise and may well do the wrong thing for code points > 127.
	Cuis: a String (Cuis has no ByteString), read in one piece."

	| resultSize |
	resultSize := requestedSize min: self size.
	resultSize = 0 ifTrue: [ ^ String new ].
	^ self stringFrom: (handle bytesAt: 1 length: resultSize) size: resultSize
]

{ #category : 'cuis extensions' }
GsExternalByteString >> at: index [
	"The byte at index (1-based) as a Character."
	(index between: 1 and: size) ifFalse: [ ^ self errorSubscriptBounds: index ].
	^ Character codePoint: (handle uint8At: index)
]

{ #category : 'cuis extensions' }
GsExternalByteString >> at: index put: aCharacter [
	"Store a Character (code point 0..255) or a byte (an Integer 0..255: GciThreadSafeInterface>>externalUtf8:
	writes UTF-8 bytes). What the image writes here is wiped by #free."
	| b |
	(index between: 1 and: size) ifFalse: [ ^ self errorSubscriptBounds: index ].
	b := aCharacter isCharacter ifTrue: [ aCharacter codePoint ] ifFalse: [ aCharacter ].
	(b isInteger and: [ b between: 0 and: 255 ]) ifFalse: [ ^ self error: 'not a byte character: ' , aCharacter printString ].
	wipeOnFree := true.
	handle uint8At: index put: b.
	^ aCharacter
]

{ #category : 'cuis extensions' }
GsExternalByteString >> do: aBlock [
	1 to: size do: [ :i | aBlock value: (self at: i) ]
]

{ #category : 'cuis extensions' }
GsExternalByteString >> free [
	"Free the memory; zero it first if the image wrote into it (#at:put:). Twice is harmless."
	(handle notNil and: [ handle isNull not ]) ifTrue: [
		wipeOnFree == true ifTrue: [ self wipe ].
		handle free ].
	handle := nil
]

{ #category : 'cuis extensions' }
GsExternalByteString >> setHandle: anExternalAddress size: anInteger [
	handle := anExternalAddress.
	size := anInteger
]

{ #category : 'cuis extensions' }
GsExternalByteString >> size [
	^ size
]

{ #category : 'cuis extensions' }
GsExternalByteString >> stringFrom: aByteArray size: n [
	"The first n bytes of aByteArray as a String, one Character per byte."
	| result |
	result := String new: n.
	1 to: n do: [ :i | result at: i put: (Character codePoint: (aByteArray at: i)) ].
	^ result
]

{ #category : 'cuis extensions' }
GsExternalByteString >> wipe [
	"Zeros over my memory, 8 bytes per primitive and the rest byte by byte."
	| words |
	words := size // 8.
	1 to: words do: [ :i | handle uint64At: 8 * (i - 1) + 1 put: 0 ].
	8 * words + 1 to: size do: [ :i | handle uint8At: i put: 0 ]
]

{ #category : 'cuis extensions' }
GsExternalByteString >> wipesOnFree [
	"Whether #free will zero my memory first (the image wrote into it)."
	^ wipeOnFree == true
]

{ #category : 'accessing' }
GsExternalByteString >> sizeNoNull [

^size - 1
]
