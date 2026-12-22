"
The class used to call the legacy non-thread-safe GCI via the Pharo FFI.
Not supported by this port; use the thread-safe interface (GciThreadSafeInterface).

Cuis: ported as it is in PharoGemStoneFFI (the library name and #isThreadSafe; no callouts). Untested.
"
Class {
	#name : 'GciLegacyInterface',
	#superclass : 'GciInterface',
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'constants' }
GciLegacyInterface class >> fileNameStem [

"Gci Lbraries are named this way:
  libgcirpc-ver1.ver2.ver3-mmodel.ext"
^ 'libgcirpc-'
]

{ #category : 'testing' }
GciLegacyInterface class >> isThreadSafe [
	^ false
]

{ #category : 'cuis extensions' }
GciLegacyInterface class >> newForGsVersion: gsVersionString [
	"Cuis: fails now, in the words of the class comment, instead of answering an instance with no callouts
	that fails only at login with doesNotUnderstand:."
	^ self error: 'GciLegacyInterface (libgcirpc) is not supported by this port; use the thread-safe interface.'
]
