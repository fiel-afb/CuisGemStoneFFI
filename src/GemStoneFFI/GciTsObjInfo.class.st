"
A representation of the GciTsObjInfo C structure, which is used by the thread-safe GCI to return certain attributes of an OopType (object).
Allocated on the C heap and must be freed.

Cuis: an ExternalStructure (Pharo: FFIStructure), as GciErrSType: members in #fieldsDesc, offsets and size from
GciStructLayout (gcits.ht 3.7.6: no bitfields; _bits is an unsigned short read with masks), #fields is the
Cuis spec with the padding written out, 1-based OFFSET_ class variables set in #initialize.
"
Class {
	#name : 'GciTsObjInfo',
	#superclass : 'ExternalStructure',
	#classVars : [
		'StructLayout',
		'OFFSET_ACCESS',
		'OFFSET_NAMEDSIZE',
		'OFFSET_OBJCLASS',
		'OFFSET_OBJECTSECURITYPOLICYID',
		'OFFSET_OBJID',
		'OFFSET_OBJSIZE',
		'OFFSET__BITS'
	],
	#pools : [
		'GciTypes'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'ffi support' }
GciTsObjInfo class >> fields [
	"Cuis: ExternalStructure>>fields, the spec that GciStructLayout derives from #fieldsDesc (padding written out)."
	^ self layout cuisFields
]

{ #category : 'field definition' }
GciTsObjInfo class >> fieldsDesc [
	"Pharo: OopType objId; OopType objClass; int64 objSize; int namedSize; uint32 access;
	uint16 objectSecurityPolicyId; uint16 _bits;
	Cuis: the same members, as (type name) pairs; OopType is read from the pool GciTypes."
	^ #(
	(OopType objId)
	(OopType objClass)
	(int64 objSize)
	(int namedSize)
	(uint32 access)
	(uint16 objectSecurityPolicyId)
	(uint16 _bits)
	)
]

{ #category : 'cuis extensions' }
GciTsObjInfo class >> initialize [
	"GciTsObjInfo initialize
	Cuis: the 1-based byte offsets of the members, from the layout of #fieldsDesc."
	StructLayout := nil.
	OFFSET_OBJID := self offsetOf: #objId.
	OFFSET_OBJCLASS := self offsetOf: #objClass.
	OFFSET_OBJSIZE := self offsetOf: #objSize.
	OFFSET_NAMEDSIZE := self offsetOf: #namedSize.
	OFFSET_ACCESS := self offsetOf: #access.
	OFFSET_OBJECTSECURITYPOLICYID := self offsetOf: #objectSecurityPolicyId.
	OFFSET__BITS := self offsetOf: #_bits.
	self compileFields.
	self byteSize = self layout byteSize ifFalse: [
		self error: 'GciTsObjInfo: the Cuis structure has ' , self byteSize printString , ' bytes, the layout ' , self layout byteSize printString ]
]

{ #category : 'cuis extensions' }
GciTsObjInfo class >> layout [
	"The GciStructLayout of #fieldsDesc."
	^ StructLayout ifNil: [ StructLayout := GciStructLayout fieldsDesc: self fieldsDesc ]
]

{ #category : 'cuis extensions' }
GciTsObjInfo class >> offsetOf: aName [
	"The 1-based offset of a member, as the accessors of ExternalAddress count."
	^ (self layout offsetOf: aName) + 1
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> _bits [
	"This method was automatically generated"
	^handle unsignedShortAt: OFFSET__BITS
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> _bits: anObject [
	"This method was automatically generated"
	handle unsignedShortAt: OFFSET__BITS put: anObject
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> access [
	"This method was automatically generated"
	^handle unsignedLongAt: OFFSET_ACCESS
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> access: anObject [
	"This method was automatically generated"
	handle unsignedLongAt: OFFSET_ACCESS put: anObject
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> namedSize [
	"This method was automatically generated"
	^handle signedLongAt: OFFSET_NAMEDSIZE
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> namedSize: anObject [
	"This method was automatically generated"
	handle signedLongAt: OFFSET_NAMEDSIZE put: anObject
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objClass [
	"This method was automatically generated"
	^handle unsignedLongLongAt: OFFSET_OBJCLASS
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objClass: anObject [
	"This method was automatically generated"
	handle unsignedLongLongAt: OFFSET_OBJCLASS put: anObject
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objId [
	"This method was automatically generated"
	^handle unsignedLongLongAt: OFFSET_OBJID
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objId: anObject [
	"This method was automatically generated"
	handle unsignedLongLongAt: OFFSET_OBJID put: anObject
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objSize [
	"This method was automatically generated"
	^handle signedLongLongAt: OFFSET_OBJSIZE
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objSize: anObject [
	"This method was automatically generated"
	handle signedLongLongAt: OFFSET_OBJSIZE put: anObject
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objectSecurityPolicyId [
	"This method was automatically generated"
	^handle unsignedShortAt: OFFSET_OBJECTSECURITYPOLICYID
]

{ #category : 'accessing structure variables' }
GciTsObjInfo >> objectSecurityPolicyId: anObject [
	"This method was automatically generated"
	handle unsignedShortAt: OFFSET_OBJECTSECURITYPOLICYID put: anObject
]
