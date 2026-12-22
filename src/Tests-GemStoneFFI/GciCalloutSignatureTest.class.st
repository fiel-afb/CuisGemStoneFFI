"
Cuis: not in PharoGemStoneFFI. Every callout of GciThreadSafeInterface, GciLegacyInterface and GsSessionGuard (a
method with a <cdecl:> pragma, those of extension packages included; #calloutClasses) has the C prototype of its function
in its comment (from PharoGemStoneFFI's ffiCall: or from gcits.hf). The Cuis FFI types are written in the pragma by
hand (GciTypes cannot be used there), so this test reads the prototype of the comment, maps each C type to the type
the pragma must have (#pragmaTypeFor:), and compares it with the ExternalLibraryFunction the pragma compiled to: the
symbol, the return type, the number and the order of the arguments. A divergence fails with the method, the argument
and both types. No login.
The reference is the comment, not the header: a comment and a pragma that are wrong together pass. That the
comments match gcits.hf is checked outside the image, against the header of the client library (by a script that
parses it, as the third external review did).
"
Class {
	#name : 'GciCalloutSignatureTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'mapping' }
GciCalloutSignatureTest class >> cTypeMap [
	"C type (without const) -> type of the Cuis FFI pragma. Any pointer is void*."
	^ Dictionary new
		at: 'OopType' put: 'uint64';
		at: 'uint64' put: 'uint64';
		at: 'BoolType' put: 'int32';
		at: 'int64' put: 'int64';
		at: 'ssize_t' put: 'int64';
		at: 'int' put: 'int32';
		at: 'int32' put: 'int32';
		at: 'ushort' put: 'uint16';
		at: 'uint16' put: 'uint16';
		at: 'unsigned short' put: 'uint16';
		at: 'size_t' put: 'uint64';
		at: 'uint32' put: 'uint32';
		at: 'uint' put: 'uint32';
		at: 'unsigned int' put: 'uint32';
		at: 'GciSession' put: 'void*';
		at: 'void' put: 'void';
		yourself
]

{ #category : 'mapping' }
GciCalloutSignatureTest class >> pragmaTypeFor: aCType [
	"The pragma type for a C type ('const char*' -> 'void*', 'BoolType' -> 'int32'), or nil if it is not known."
	| words t |
	words := (aCType substrings) reject: [ :w | w = 'const' ].
	t := words inject: '' into: [ :a :w | a isEmpty ifTrue: [ w ] ifFalse: [ a , ' ' , w ] ].
	((t includes: $*) or: [ t includes: $[ ]) ifTrue: [ ^ 'void*' ].
	^ self cTypeMap at: t ifAbsent: [ nil ]
]

{ #category : 'parsing' }
GciCalloutSignatureTest class >> cPrototypeIn: aSourceString [
	"From the first comment of a method's source, the first C prototype 'ret GciName(args)':
	{ name. return type. Array of argument types (the parameter names dropped) }, or nil."
	| start stop comment |
	start := aSourceString indexOf: $".
	start = 0 ifTrue: [ ^ nil ].
	stop := aSourceString indexOf: $" startingAt: start + 1.
	stop = 0 ifTrue: [ ^ nil ].
	comment := aSourceString copyFrom: start + 1 to: stop - 1.
	comment lines do: [ :line | | proto |
		proto := self prototypeInLine: line.
		proto ifNotNil: [ ^ proto ] ].
	^ nil
]

{ #category : 'parsing' }
GciCalloutSignatureTest class >> prototypeInLine: aLine [
	"'BoolType GciTsLogout(void *sess, GciErrSType *gsError)' -> #('GciTsLogout' 'BoolType' #('void *' 'GciErrSType *')); nil if the line has none."
	| i |
	i := 0.
	[ i := aLine indexOfSubCollection: 'Gci' startingAt: i + 1.
	  i > 0 ] whileTrue: [ | j symbol k close args |
		j := i.
		[ j <= aLine size and: [ (aLine at: j) isAlphaNumeric or: [ (aLine at: j) = $_ ] ] ] whileTrue: [ j := j + 1 ].
		symbol := aLine copyFrom: i to: j - 1.
		k := j.
		[ k <= aLine size and: [ (aLine at: k) = $  ] ] whileTrue: [ k := k + 1 ].
		(k <= aLine size and: [ (aLine at: k) = $( ]) ifTrue: [
			close := aLine indexOf: $) startingAt: k.
			close = 0 ifTrue: [ ^ nil ].
			args := ((aLine copyFrom: k + 1 to: close - 1) findTokens: ',')
				collect: [ :a | self typeOfParameter: a withBlanksTrimmed ].
			args := args reject: [ :a | a isEmpty or: [ a = 'void' ] ].
			^ { symbol. (aLine copyFrom: 1 to: i - 1) withBlanksTrimmed. args asArray } ] ].
	^ nil
]

{ #category : 'parsing' }
GciCalloutSignatureTest class >> typeOfParameter: aParameter [
	"'const char* sourceString' -> 'const char*'; 'int flags' -> 'int'; 'GciErrSType *err' -> 'GciErrSType *'."
	| p words |
	p := aParameter withBlanksTrimmed.
	(p includes: $*) ifTrue: [ ^ p copyFrom: 1 to: (p findLast: [ :c | c = $* ]) ].
	words := p substrings.
	words size <= 1 ifTrue: [ ^ p ].
	^ (words allButLast inject: '' into: [ :a :w | a isEmpty ifTrue: [ w ] ifFalse: [ a , ' ' , w ] ])
]

{ #category : 'checking' }
GciCalloutSignatureTest class >> calloutClasses [
	"The classes with callouts: the two interfaces and the finalization executor (GciTsNbLogout)."
	^ { GciThreadSafeInterface. GciLegacyInterface. GsSessionGuard }
]

{ #category : 'checking' }
GciCalloutSignatureTest class >> calloutSelectorsOf: aClass [
	^ (aClass selectors select: [ :sel | (self externalFunctionOf: (aClass compiledMethodAt: sel)) notNil ]) asSortedCollection asArray
]

{ #category : 'checking' }
GciCalloutSignatureTest class >> externalFunctionOf: aCompiledMethod [
	^ aCompiledMethod literals detect: [ :l | l isKindOf: ExternalFunction ] ifNone: [ nil ]
]

{ #category : 'checking' }
GciCalloutSignatureTest class >> divergencesOf: aCompiledMethod source: aSourceString label: aLabel [
	"What differs between the C prototype in the comment and the pragma: one line each, naming aLabel (the method),
	the argument (1-based) and both types."
	| out fn proto pragmaRet pragmaArgs cRet cArgs |
	out := OrderedCollection new.
	fn := self externalFunctionOf: aCompiledMethod.
	fn ifNil: [ ^ { aLabel , ': no <cdecl:> callout' } ].
	proto := self cPrototypeIn: aSourceString.
	proto ifNil: [ ^ { aLabel , ': no C prototype (ret GciName(args)) in the comment' } ].
	fn name asPlainString asString = proto first asString ifFalse: [
		out add: aLabel , ': symbol: the comment says ' , proto first , ', the pragma ' , fn name printString ].
	pragmaRet := fn argTypes first printString.
	pragmaArgs := fn argTypes allButFirst collect: [ :t | t printString ].
	cRet := self pragmaTypeFor: proto second.
	cRet = pragmaRet ifFalse: [
		out add: aLabel , ': return: C ' , proto second printString , ' is ' , cRet printString , ', the pragma says ' , pragmaRet ].
	cArgs := proto third collect: [ :t | self pragmaTypeFor: t ].
	cArgs size = pragmaArgs size ifFalse: [
		out add: aLabel , ': ' , cArgs size printString , ' arguments in C, ' , pragmaArgs size printString , ' in the pragma' ].
	1 to: (cArgs size min: pragmaArgs size) do: [ :i |
		(cArgs at: i) = (pragmaArgs at: i) ifFalse: [
			out add: aLabel , ': argument ' , i printString , ': C ' , (proto third at: i) printString , ' is ' , (cArgs at: i) printString , ', the pragma says ' , (pragmaArgs at: i) ] ].
	^ out asArray
]

{ #category : 'checking' }
GciCalloutSignatureTest class >> divergencesOfClass: aClass [
	^ (self calloutSelectorsOf: aClass) inject: #() into: [ :all :sel |
		all , (self divergencesOf: (aClass compiledMethodAt: sel) source: (aClass sourceCodeAt: sel) asString label: aClass name , '>>' , sel) ]
]

{ #category : 'private' }
GciCalloutSignatureTest >> compiledCopyOf: aSourceString [
	"aSourceString compiled for GciThreadSafeInterface, not installed."
	^ (GciThreadSafeInterface compilerClass new compile: aSourceString in: GciThreadSafeInterface notifying: nil ifFail: [ nil ]) generate
]

{ #category : 'private' }
GciCalloutSignatureTest >> divergencesOfMutation: aBlock [
	"Divergences of a copy of #gciTsNbPoll:timeoutMs:gsError: whose source aBlock changed."
	| src |
	src := aBlock value: (GciThreadSafeInterface sourceCodeAt: #gciTsNbPoll:timeoutMs:gsError:) asString.
	^ self class divergencesOf: (self compiledCopyOf: src) source: src label: 'copy'
]

{ #category : 'cuis extensions' }
GciCalloutSignatureTest >> needsStone [
	^ false
]

{ #category : 'tests' }
GciCalloutSignatureTest >> testEveryCalloutMatchesItsCPrototype [
	| divergences count |
	count := self class calloutClasses inject: 0 into: [ :n :c | n + (self class calloutSelectorsOf: c) size ].
	"GciThreadSafeInterface: 15 callouts in GemStoneFFI, more if an extension package adds them; GsSessionGuard 1;
	GciLegacyInterface none (as in PharoGemStoneFFI)."
	self assert: count >= 16.
	self assert: (self class calloutSelectorsOf: GsSessionGuard) size equals: 1.
	divergences := self class calloutClasses inject: #() into: [ :all :c | all , (self class divergencesOfClass: c) ].
	self assert: divergences isEmpty description: [ divergences inject: '' into: [ :a :d | a , d , String newLineString ] ]
]

{ #category : 'tests' }
GciCalloutSignatureTest >> testTheCheckCatchesAMutatedPragma [
	"A copy of a callout (GciTsNbPoll: void* int32 void* -> int32) with its pragma changed one way at a time."
	| d |
	self assert: (self divergencesOfMutation: [ :s | s ]) isEmpty.
	d := self divergencesOfMutation: [ :s | s copyReplaceAll: '(void* int32 void*)' with: '(void* int64 void*)' ].
	self assert: d size equals: 1.
	self assert: (d first includesSubString: 'argument 2').
	self assert: (d first includesSubString: 'int64').
	d := self divergencesOfMutation: [ :s | s copyReplaceAll: '<cdecl: int32 ' with: '<cdecl: uint64 ' ].
	self assert: d size equals: 1.
	self assert: (d first includesSubString: 'return').
	d := self divergencesOfMutation: [ :s | s copyReplaceAll: '''GciTsNbPoll''' with: '''GciTsNbPol''' ].
	self assert: d size equals: 1.
	self assert: (d first includesSubString: 'symbol').
	d := self divergencesOfMutation: [ :s | s copyReplaceAll: '(void* int32 void*)' with: '(void* void* int32)' ].
	self assert: d size equals: 2.
	self assert: (d first includesSubString: 'argument 2').
	d := self divergencesOfMutation: [ :s | s copyReplaceAll: '(void* int32 void*)' with: '(void* int32)' ].
	self assert: (d first includesSubString: '3 arguments in C, 2 in the pragma')
]

{ #category : 'tests' }
GciCalloutSignatureTest >> testCTypes [
	self assert: (self class pragmaTypeFor: 'OopType') equals: 'uint64'.
	self assert: (self class pragmaTypeFor: 'BoolType') equals: 'int32'.
	self assert: (self class pragmaTypeFor: 'const char*') equals: 'void*'.
	self assert: (self class pragmaTypeFor: 'void *') equals: 'void*'.
	self assert: (self class pragmaTypeFor: 'ushort') equals: 'uint16'.
	self assert: (self class pragmaTypeFor: 'size_t') equals: 'uint64'.
	self assert: (self class pragmaTypeFor: 'long') isNil.
	self assert: (self class prototypeInLine: 'BoolType GciTsLogout(void *sess, GciErrSType *gsError)')
		equals: #('GciTsLogout' 'BoolType' #('void *' 'GciErrSType *')).
	self assert: (self class prototypeInLine: 'int GciTsNbPoll(void * sess, int timeoutMs, GciErrSType *gsError)') third
		equals: #('void *' 'int' 'GciErrSType *').
	self assert: (self class prototypeInLine: 'Low level FFI call to logout using the Gci thread-safe library.') isNil
]
