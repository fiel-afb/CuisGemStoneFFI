"
Cuis: ours, not in PharoGemStoneFFI. The NRS GsNetworkResource writes (required fields only, with #log:,
with #dir:, with both), the trim of every field (issue #5), an Integer netldi, the two gem resource names,
and the required fields refused when nil or empty. None logs in.
"
Class {
	#name : 'GsNetworkResourceTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> needsStone [
	"Cuis: strings only, none of these tests logs in: no stone, so no leak check."
	^ false
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testDebugGemName [
	self assert: (GsNetworkResource newDebugGemOnHost: 'host' netldi: '50377') name equals: 'gemnetdebug'
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testDefaultGemName [
	self assert: (GsNetworkResource newDefaultGemOnHost: 'host' netldi: '50377') name equals: 'gemnetobject'
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testEmptyHostFails [
	self should: [ GsNetworkResource newForStoneNamed: 'gs64stone' host: nil netldi: '50377' ] raise: Error;
		should: [ GsNetworkResource newForStoneNamed: 'gs64stone' host: '' netldi: '50377' ] raise: Error;
		should: [ GsNetworkResource newForStoneNamed: 'gs64stone' host: '   ' netldi: '50377' ] raise: Error
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testEmptyNameFails [
	self should: [ GsNetworkResource newForStoneNamed: nil host: 'host' netldi: '50377' ] raise: Error;
		should: [ GsNetworkResource newForStoneNamed: '' host: 'host' netldi: '50377' ] raise: Error;
		should: [ GsNetworkResource newForStoneNamed: '   ' host: 'host' netldi: '50377' ] raise: Error
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testEmptyNetldiFails [
	self should: [ GsNetworkResource newForStoneNamed: 'gs64stone' host: 'host' netldi: nil ] raise: Error;
		should: [ GsNetworkResource newForStoneNamed: 'gs64stone' host: 'host' netldi: '' ] raise: Error;
		should: [ GsNetworkResource newForStoneNamed: 'gs64stone' host: 'host' netldi: '   ' ] raise: Error
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testIntegerNetldi [
	| nrs |
	nrs := GsNetworkResource newForStoneNamed: 'gs64stone' host: 'host' netldi: 50377.
	self assert: nrs netldi equals: '50377';
		assert: nrs asNrsString equals: '!@host#netldi:50377!gs64stone'
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testNrsRequiredOnly [
	self assert: (GsNetworkResource newForStoneNamed: 'gs64stone' host: 'host' netldi: '50377') asNrsString
		equals: '!@host#netldi:50377!gs64stone'
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testNrsWithDirPattern [
	self assert: (GsNetworkResource newWithName: 'gs64stone' host: 'host' netldi: '50377'
			dirPattern: '/tmp' logPattern: nil) asNrsString
		equals: '!@host#netldi:50377#dir:/tmp!gs64stone'
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testNrsWithLogAndDirPatterns [
	"Cuis: #log: before #dir:, the order asNrsString writes them in."
	self assert: (GsNetworkResource newWithName: 'gs64stone' host: 'host' netldi: '50377'
			dirPattern: '/tmp' logPattern: 'gem%N.log') asNrsString
		equals: '!@host#netldi:50377#log:gem%N.log#dir:/tmp!gs64stone'
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testNrsWithLogPattern [
	self assert: (GsNetworkResource newWithName: 'gs64stone' host: 'host' netldi: '50377'
			dirPattern: nil logPattern: 'gem%N.log') asNrsString
		equals: '!@host#netldi:50377#log:gem%N.log!gs64stone'
]

{ #category : 'cuis extensions' }
GsNetworkResourceTest >> testTrimsEveryField [
	"Cuis: issue #5 of PharoGemStoneFFI, on the five fields."
	| nrs |
	nrs := GsNetworkResource newWithName: ' gs64stone ' host: ' host ' netldi: ' 50377 '
		dirPattern: ' /tmp ' logPattern: ' gem.log '.
	self assert: nrs name equals: 'gs64stone';
		assert: nrs host equals: 'host';
		assert: nrs netldi equals: '50377';
		assert: nrs dirPattern equals: '/tmp';
		assert: nrs logPattern equals: 'gem.log';
		assert: nrs asNrsString equals: '!@host#netldi:50377#log:gem.log#dir:/tmp!gs64stone'
]
