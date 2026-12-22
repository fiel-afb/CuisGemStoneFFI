"
Cuis: ours, not in PharoGemStoneFFI. SmallInteger>>asGemStoneOop and GciInterface class>>oopToSmallInt: (both
fixed for negative SmallIntegers): the round trip at 0, 42, -1 and both ends of the range, the OOP of -1, and
an Integer outside the range. None logs in.
"
Class {
	#name : 'GciOopConversionTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'cuis extensions' }
GciOopConversionTest >> needsStone [
	"Cuis: arithmetic only, none of these tests logs in: no stone, so no leak check."
	^ false
]

{ #category : 'cuis extensions' }
GciOopConversionTest >> testMinusOneIsAnUnsignedOop [
	"Cuis: the OOP of -1 is the uint64 of two's complement, tag bits included."
	| oop |
	oop := -1 asGemStoneOop.
	self assert: oop >= 0;
		assert: oop class identicalTo: LargePositiveInteger;
		assert: oop equals: 16rFFFFFFFFFFFFFFFA;
		assert: (GciInterface oopIsSmallInt: oop)
]

{ #category : 'cuis extensions' }
GciOopConversionTest >> testOutOfRangeHasNoOop [
	"Cuis: the SmallInteger of the 64-bit VM is the GemStone SmallInteger (61 bits); one past it is a LargeInteger."
	self assert: SmallInteger maxVal equals: (2 raisedTo: 60) - 1;
		assert: SmallInteger minVal equals: (2 raisedTo: 60) negated.
	self should: [ (2 raisedTo: 60) asGemStoneOop ] raise: Error;
		should: [ ((2 raisedTo: 60) negated - 1) asGemStoneOop ] raise: Error
]

{ #category : 'cuis extensions' }
GciOopConversionTest >> testRoundTrip [
	{ 0. 42. -1. (2 raisedTo: 60) negated. (2 raisedTo: 60) - 1 } do: [ :x |
		self assert: (GciInterface oopToSmallInt: x asGemStoneOop) equals: x ]
]
