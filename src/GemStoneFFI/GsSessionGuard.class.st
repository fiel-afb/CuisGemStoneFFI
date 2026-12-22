"
Cuis (not in PharoGemStoneFFI): the guard of a logged-in GciThreadSafeInterface. I hold only the GciSession
handle (the interface's own ExternalData, whose address I null after my logout) and the path of the client
library, and I know one GCI function, GciTsNbLogout. I am not a GciInterface: I cannot execute, I am not
counted among the interfaces, and my logout cannot touch an interface in use (I act only once the garbage
collector has taken the interface; then I null its handle, so that it is never used for a call again).

GciThreadSafeInterface>>guardSession registers the interface in the Cuis FinalizationRegistry with me as the
executor (#sessionCollected). If the interface is garbage collected while still logged in (the program dropped
its GsSession, and everything else that reached the interface, without a logout), the finalization tells me and
I log the session out (GciTsNbLogout, from a background process), so the gem does not stay until the VM quits,
and I record it in GsSession class>>droppedSessions (the cleanup is visible, not silent).
A logout of the interface removes the registration and makes me forget the session (#forget).
"
Class {
	#name : 'GsSessionGuard',
	#superclass : 'ExternalLibrary',
	#instVars : [
		'session'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'instance creation' }
GsSessionGuard class >> session: aGciSession library: aLibraryPath [
	^ self new setSession: aGciSession library: aLibraryPath
]

{ #category : 'ffi calls' }
GsSessionGuard >> gciTsNbLogout: sess gsError: gsError [
	"BoolType GciTsNbLogout(GciSession sess, GciErrSType *err); the library is my name (see #setSession:library:)."
	<cdecl: int32 'GciTsNbLogout' (void* void*)>
	^ self externalCallFailed
]

{ #category : 'initialization' }
GsSessionGuard >> initialize [
	"ExternalLibrary>>initialize takes the module name from the class; mine comes from #setSession:library:."
	handle := ExternalAddress new
]

{ #category : 'accessing' }
GsSessionGuard >> forget [
	"The interface logged out (or lost the session): nothing to guard."
	session := nil
]

{ #category : 'testing' }
GsSessionGuard >> isGuarding [
	^ session notNil
]

{ #category : 'logout' }
GsSessionGuard >> logoutNb [
	"GciTsNbLogout of the session, inside the FFI mutex. The callout's cached function address is cleared first, so
	that it is looked up in my library (as GciInterface class>>resetFfiMethods does when versions change)."
	| s gsError lit |
	s := session.
	s ifNil: [ ^ self ].
	session := nil.
	lit := (self class compiledMethodAt: #gciTsNbLogout:gsError:) literalAt: 1.
	gsError := GciErrSType externalNew.
	[ GciInterface ffiMutex critical: [
		((lit isKindOf: ExternalFunction) and: [ lit getHandle notNil ]) ifTrue: [ lit getHandle beNull ].
		self gciTsNbLogout: s gsError: gsError getHandle.
		"The handle is the interface's own object (an ExternalData): with its address nulled in place, the
		interface (which the finalization keeps until it is really collected, and a weak registry can still
		answer) no longer counts as logged in (GciThreadSafeInterface>>hasLiveSession) and is never used for a
		call again."
		(s isKindOf: ExternalAddress) ifTrue: [ s beNull ] ifFalse: [ s getHandle beNull ] ] ]
			ensure: [ gsError free ].
	GsSession noteDroppedSession: s printString reason: 'interface garbage collected while logged in: GciTsNbLogout by its GsSessionGuard'
]

{ #category : 'printing' }
GsSessionGuard >> printOn: aStream [
	aStream nextPutAll: 'a GsSessionGuard'; nextPutAll: (session isNil ifTrue: [ ' (nothing to guard)' ] ifFalse: [ ' (guarding a session)' ])
]

{ #category : 'finalization' }
GsSessionGuard >> sessionCollected [
	"Sent by the finalization process: the interface I guard was garbage collected while logged in. The logout
	(GciTsNbLogout: it does not wait for the gem) runs in a background process, not in the finalization process."
	session ifNil: [ ^ self ].
	[ [ self logoutNb ] on: Error do: [ :e | e return: nil ] ]
		forkAt: Processor userBackgroundPriority named: 'GemStoneFFI: logout of a collected session'
]

{ #category : 'initialization' }
GsSessionGuard >> setSession: aGciSession library: aLibraryPath [
	session := aGciSession.
	name := aLibraryPath asUtf8BytesOrByteString.
	handle := ExternalAddress new
]
