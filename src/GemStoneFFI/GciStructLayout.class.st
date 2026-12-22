"
I compute the layout of a C structure from the description of its members: the byte offset of each member, the
size of the structure and its alignment. I play the part of what Pharo's UFFI does with the #fieldsDesc of an
FFIStructure (PharoGemStoneFFI has no class like me; UFFI computes the OFFSET_ class variables there).

Cuis: the structure compiler of the Cuis FFI lays the members of an ExternalStructure end to end, without
alignment, so GciErrSType and GciTsObjInfo ask me for the offsets and for a Cuis #fields spec with the padding
written out (#cuisFields).

A description is an Array of (type name) or (type name count), in the order of the C declaration, e.g.
	#( (OopType category) (OopTypeArray10 args) (int32 number) (uint8 fatal) (CharArray1025 message) )
A type is a scalar type name (char int8 uint8 int16 uint16 short int32 uint32 int uint int64 uint64 float double
pointer) or a variable of the pool GciTypes, whose value is a scalar type name (OopType = #uint64) or an
array type #(scalarType count) (OopTypeArray10 = #(#uint64 10)).

The rules are those of the C compilers for x86-64 on the two ABIs this package runs on, System V (Linux, macOS)
and Microsoft x64 (Windows), which agree for these types: a scalar of size 1, 2, 4 or 8 is aligned to its size;
an array to its element; the structure to its most aligned member, and its size is rounded up to a multiple of
that alignment (the final padding). Bitfields, unions, nested structures, long double and #pragma pack are not
handled: a description that needs them is refused, not approximated.
"
Class {
	#name : 'GciStructLayout',
	#superclass : 'Object',
	#instVars : [
		'names',
		'scalarTypes',
		'counts',
		'offsets',
		'byteSize',
		'alignment'
	],
	#pools : [
		'GciTypes'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'instance creation' }
GciStructLayout class >> fieldsDesc: anArray [
	"The layout of the structure described by anArray (see the class comment)."
	^ self new setFieldsDesc: anArray
]

{ #category : 'types' }
GciStructLayout class >> scalarTypeNamed: aSymbol [
	"The canonical Cuis FFI name of a C scalar type (int -> int32, uint -> uint32, short -> int16), or nil."
	aSymbol = #int ifTrue: [ ^ #int32 ].
	aSymbol = #uint ifTrue: [ ^ #uint32 ].
	aSymbol = #short ifTrue: [ ^ #int16 ].
	aSymbol = #ushort ifTrue: [ ^ #uint16 ].
	^ (self scalarSizes includesKey: aSymbol) ifTrue: [ aSymbol ] ifFalse: [ nil ]
]

{ #category : 'types' }
GciStructLayout class >> scalarSizes [
	"Bytes of each scalar type, on a 64-bit VM (the only kind this package supports)."
	^ Dictionary new
		at: #char put: 1; at: #int8 put: 1; at: #uint8 put: 1;
		at: #int16 put: 2; at: #uint16 put: 2;
		at: #int32 put: 4; at: #uint32 put: 4; at: #float put: 4;
		at: #int64 put: 8; at: #uint64 put: 8; at: #double put: 8; at: #pointer put: 8;
		yourself
]

{ #category : 'accessing' }
GciStructLayout >> alignment [
	"The alignment of the structure: that of its most aligned member."
	^ alignment
]

{ #category : 'accessing' }
GciStructLayout >> byteSize [
	"sizeof() of the structure, the final padding included."
	^ byteSize
]

{ #category : 'accessing' }
GciStructLayout >> countOf: aName [
	"1 for a scalar member, the number of elements for an array."
	^ counts at: (self indexOf: aName)
]

{ #category : 'converting' }
GciStructLayout >> cuisFields [
	"The #fields spec for a Cuis ExternalStructure with this layout: the members at their offsets, with the padding
	written out as unnamed (nil 'uint8' n) members, so that the Cuis structure compiler, which does not align, gets
	the same offsets and the same size."
	| out cursor |
	out := OrderedCollection new.
	cursor := 0.
	names withIndexDo: [ :n :i | | total |
		(offsets at: i) > cursor ifTrue: [ out add: { nil. 'uint8'. (offsets at: i) - cursor } ].
		total := (self sizeOfScalar: (scalarTypes at: i)) * (counts at: i).
		out add: ((counts at: i) = 1
			ifTrue: [ { n. (scalarTypes at: i) asString } ]
			ifFalse: [ { n. (scalarTypes at: i) asString. total } ]).
		cursor := (offsets at: i) + total ].
	byteSize > cursor ifTrue: [ out add: { nil. 'uint8'. byteSize - cursor } ].
	^ out asArray
]

{ #category : 'private' }
GciStructLayout >> indexOf: aName [
	| i |
	i := names indexOf: aName asSymbol.
	i = 0 ifTrue: [ ^ self error: 'no member named ' , aName printString ].
	^ i
]

{ #category : 'accessing' }
GciStructLayout >> memberNames [
	^ names copy
]

{ #category : 'accessing' }
GciStructLayout >> offsetOf: aName [
	"The byte offset of the member aName from the start of the structure (0-based, as offsetof() in C)."
	^ offsets at: (self indexOf: aName)
]

{ #category : 'printing' }
GciStructLayout >> printOn: aStream [
	aStream nextPutAll: 'a GciStructLayout('.
	names withIndexDo: [ :n :i |
		aStream nextPutAll: n; nextPut: $@; print: (offsets at: i); space ].
	aStream nextPutAll: 'sizeof '; print: byteSize; nextPut: $)
]

{ #category : 'private' }
GciStructLayout >> resolveType: aTypeName [
	"A pair (scalarType count) for a member type: a scalar type name, or a GciTypes variable."
	| value scalar |
	value := GciTypes classPool at: aTypeName asSymbol ifAbsent: [ aTypeName asSymbol ].
	value isSymbol ifTrue: [
		scalar := self class scalarTypeNamed: value.
		scalar ifNil: [ ^ self error: 'GciStructLayout: unsupported C type ' , aTypeName printString ].
		^ { scalar. 1 } ].
	(value isArray and: [ value size = 2 and: [ value second isInteger and: [ value second > 0 ] ] ])
		ifFalse: [ ^ self error: 'GciStructLayout: unsupported C type ' , aTypeName printString ].
	scalar := self class scalarTypeNamed: value first asSymbol.
	scalar ifNil: [ ^ self error: 'GciStructLayout: unsupported element type in ' , aTypeName printString ].
	^ { scalar. value second }
]

{ #category : 'initialization' }
GciStructLayout >> setFieldsDesc: anArray [
	"Lay the members out, in order, each at the next offset that is a multiple of its alignment."
	| cursor |
	names := OrderedCollection new.
	scalarTypes := OrderedCollection new.
	counts := OrderedCollection new.
	offsets := OrderedCollection new.
	alignment := 1.
	cursor := 0.
	anArray do: [ :member | | pair count size align |
		(member isArray and: [ (member size between: 2 and: 3) and: [ member second isSymbol ] ])
			ifFalse: [ ^ self error: 'GciStructLayout: a member is (type name) or (type name count), not ' , member printString ].
		(names includes: member second) ifTrue: [ ^ self error: 'GciStructLayout: member ' , member second , ' twice' ].
		pair := self resolveType: member first.
		count := pair second.
		member size = 3 ifTrue: [
			(member third isInteger and: [ member third > 0 and: [ count = 1 ] ])
				ifFalse: [ ^ self error: 'GciStructLayout: bad element count in ' , member printString ].
			count := member third ].
		size := self sizeOfScalar: pair first.
		align := size.
		cursor := cursor + (align - (cursor \\ align) \\ align).
		names add: member second.
		scalarTypes add: pair first.
		counts add: count.
		offsets add: cursor.
		alignment := alignment max: align.
		cursor := cursor + (size * count) ].
	byteSize := cursor + (alignment - (cursor \\ alignment) \\ alignment).
	names := names asArray.
	scalarTypes := scalarTypes asArray.
	counts := counts asArray.
	offsets := offsets asArray
]

{ #category : 'accessing' }
GciStructLayout >> sizeOf: aName [
	"Bytes the member aName takes (all the elements of an array)."
	| i |
	i := self indexOf: aName.
	^ (self sizeOfScalar: (scalarTypes at: i)) * (counts at: i)
]

{ #category : 'private' }
GciStructLayout >> sizeOfScalar: aSymbol [
	^ self class scalarSizes at: aSymbol
]
