Extension { #name : 'SmallInteger' }

{ #category : '*GemStoneFFI' }
SmallInteger >> asGemStoneOop [
"666 asGemStoneOop
Fix (not in PharoGemStoneFFI): a negative SmallInteger becomes the unsigned 64-bit OopType.
Cuis: no range check here: a SmallInteger of the 64-bit VM is -2^60..2^60-1, the GemStone SmallInteger
(61 bits), so every receiver fits; an Integer outside it is a LargeInteger, which does not understand
this message (GciOopConversionTest>>testOutOfRangeHasNoOop)."
^((self bitShift: GciInterface OOP_NUM_TAG_BITS) bitOr: GciInterface OOP_TAG_SMALLINT) bitAnd: 16rFFFFFFFFFFFFFFFF
]
