"
Cuis: the test of PharoGemStoneFFI, unchanged (#assert:identicalTo: is GemStoneFFITestCase's).
"
Class {
	#name : 'GciInterfaceTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'tests' }
GciInterfaceTest >> testAsLocalObject [

self 
	assert: (GciInterface asLocalObject: GciInterface oopTrue) identicalTo: true ;
	assert: (GciInterface asLocalObject: GciInterface oopFalse) identicalTo: false ;
	assert: (GciInterface asLocalObject: GciInterface oopNil) identicalTo: nil ;
	assert: (GciInterface oopIsSmallInt: 5330) ;
	deny: (GciInterface oopIsSmallInt: 5332) ;
	assert: (GciInterface asLocalObject: 5330) identicalTo: 666 ;
	assert: (GciInterface asLocalObject: GciInterface OOP_CLASS_SYMBOL) identicalTo: Object .
^ self
]

{ #category : 'cuis extensions' }
GciInterfaceTest >> needsStone [
	"Cuis: no login, so no leak check."
	^ false
]
