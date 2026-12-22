"
Cuis: ours, not in PharoGemStoneFFI. GciLegacyInterface has no callouts: a session that asks for it
(threadSafe: false) fails at once, with the words of its class comment. None logs in.
"
Class {
	#name : 'GciLegacyInterfaceTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'cuis extensions' }
GciLegacyInterfaceTest >> needsStone [
	"Cuis: no library is loaded and none of these tests logs in: no stone, so no leak check."
	^ false
]

{ #category : 'cuis extensions' }
GciLegacyInterfaceTest >> testNotThreadSafeFailsAtOnce [
	| messages |
	messages := { [ GsSession newForGsVersion: '3.7.6' threadSafe: false ].
		[ GsSession newForGsVersion: '3.7.6' threadSafe: false stone: 'gs64stone' host: 'host' netldi: '50377' ].
		[ GciLegacyInterface newForGsVersion: '3.7.6' ] } collect: [ :b |
			b on: Error do: [ :e | e return: e messageText ] ].
	messages do: [ :m |
		self assert: m equals: 'GciLegacyInterface (libgcirpc) is not supported by this port; use the thread-safe interface.' ]
]
