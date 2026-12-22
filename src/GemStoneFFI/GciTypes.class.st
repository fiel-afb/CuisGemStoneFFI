"
A pool variable used to represent various C types used by the GCI.

Cuis: a SharedPool. The Cuis FFI reads the types of a <cdecl:> pragma by name when the method is
compiled, so these variables cannot stand in the callout pragmas the way OopType and BoolType stand in
the ffiCall: specs of PharoGemStoneFFI. The pragmas spell the types out (OopType = uint64,
BoolType = int32) and the method comment of each callout gives the C prototype with the GCI types.
The variables hold the same type names, for reference.
"
Class {
	#name : 'GciTypes',
	#superclass : 'SharedPool',
	#classVars : [
		'BoolType',
		'CharArray1025',
		'OopType',
		'OopTypeArray10'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'class initialization' }
GciTypes class >> initialize [
	"GciTypes initialize"
	"Cuis: type names as the Cuis FFI spells them; the arrays as (type count) pairs (Pharo: FFIArray types)."
	OopType := #uint64 .
	OopTypeArray10 := #(#uint64 10).
	CharArray1025 := #(#char 1025) .
	BoolType := #int32 .
]
