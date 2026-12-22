"
Cuis: the tests of PharoGemStoneFFI, unchanged, and ours ('cuis extensions'): bounds of #at: and #at:put:,
the three readers, the NUL refused, #null, #free twice, #sizeNoNull and which buffers #free wipes.
"
Class {
	#name : 'GsExternalByteStringTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'tests' }
GsExternalByteStringTest >> testNewFromByteString [
 |  srcStr str |
	srcStr := 'abc' .
	str := GsExternalByteString newFromByteString: srcStr.
	[ self assert: str class identicalTo: GsExternalByteString ;
		 	assert: str size equals: (srcStr size + 1) ;
			assert: str sizeNoNull equals: srcStr size ;
			assert: str asByteString equals: srcStr 
		] ensure:[ str free ].
	^self
]

{ #category : 'tests' }
GsExternalByteStringTest >> testNewWithNull [

 | sz str |
	sz := 16 .
	str := GsExternalByteString newWithNull: sz.
	[ self assert: str class identicalTo: GsExternalByteString ;
		 assert: str size equals: (sz + 1) ] ensure:[ str free ].
	^self
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> needsStone [
	"Cuis: C memory only, none of these tests logs in: no stone, so no leak check."
	^ false
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testAsByteArrayOfSizeOverSizeFails [
	| str |
	str := GsExternalByteString newFromByteString: 'abc'.
	[ self assert: (str asByteArrayOfSize: 2) equals: #[97 98];
		assert: (str asByteArrayOfSize: 0) equals: #[];
		should: [ str asByteArrayOfSize: str size + 1 ] raise: Error ] ensure: [ str free ]
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testAsByteStringCutsAtTheFirstNul [
	| str |
	str := GsExternalByteString new: 6.
	[ 'ab' , (String with: Character null) , 'xyz' withIndexDo: [ :c :i | str at: i put: c ].
	self assert: str asByteString equals: 'ab'.
	str at: 3 put: $c.
	self assert: str asByteString equals: 'abcxyz' ] ensure: [ str free ]
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testAsByteStringOfSizeOverSizeAnswersSize [
	| str |
	str := GsExternalByteString new: 4.
	[ 'abcd' withIndexDo: [ :c :i | str at: i put: c ].
	self assert: (str asByteStringOfSize: 10) equals: 'abcd';
		assert: (str asByteStringOfSize: 2) equals: 'ab';
		assert: (str asByteStringOfSize: 0) equals: '' ] ensure: [ str free ]
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testAtOutOfBoundsFails [
	| str |
	str := GsExternalByteString newFromByteString: 'abc'.
	[ self assert: (str at: 1) equals: $a;
		assert: (str at: 4) equals: Character null;
		should: [ str at: 0 ] raise: Error;
		should: [ str at: str size + 1 ] raise: Error ] ensure: [ str free ]
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testAtPutOutOfBoundsFails [
	| str |
	str := GsExternalByteString new: 3.
	[ str at: 1 put: $x; at: 2 put: 121; at: 3 put: (Character codePoint: 255).
	self assert: (str asByteArrayOfSize: 3) equals: #[120 121 255];
		should: [ str at: 0 put: $a ] raise: Error;
		should: [ str at: str size + 1 put: $a ] raise: Error;
		should: [ str at: 1 put: 256 ] raise: Error;
		should: [ str at: 1 put: -1 ] raise: Error;
		should: [ str at: 1 put: 'a' ] raise: Error ] ensure: [ str free ]
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testFreeTwice [
	| str |
	str := GsExternalByteString newFromByteString: 'secret'.
	str free.
	self assert: str getHandle isNil.
	str free.
	self assert: str getHandle isNil.
	GsExternalByteString null free; free
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testNewFromByteStringRefusesNul [
	self should: [ GsExternalByteString newFromByteString: 'ab' , (String with: Character null) , 'c' ] raise: Error
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testNull [
	| str |
	str := GsExternalByteString null.
	self assert: str getHandle isNil;
		assert: str size equals: 0;
		assert: str asByteString equals: ''
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testSizeNoNull [
	| str |
	str := GsExternalByteString newWithNull: 7.
	[ self assert: str size equals: 8;
		assert: str sizeNoNull equals: 7 ] ensure: [ str free ]
]

{ #category : 'cuis extensions' }
GsExternalByteStringTest >> testWipeOnlyWhatTheImageWrote [
	| result secret |
	result := GsExternalByteString newWithNull: 1024.
	secret := GsExternalByteString newFromByteString: 'a password of 21 byte'.
	[ self deny: result wipesOnFree;
		assert: secret wipesOnFree.
	secret wipe.
	self assert: (secret asByteArrayOfSize: secret size) equals: (ByteArray new: secret size) ]
		ensure: [ result free. secret free ]
]
