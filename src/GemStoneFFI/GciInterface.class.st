"
Abstract superclass for Gci interfaces. Contains behavior used by both the thread-safe and non-thread-safe subclasses.

Cuis: my superclass is ExternalLibrary (PharoGemStoneFFI: Object). In Cuis a callout method declared with a
<cdecl:> pragma and no module runs against the library whose name its receiver holds, so each instance
is the library at its #gsLibraryPath (Pharo: ffiCall: ... library: self gsLibraryPath).
"
Class {
	#name : 'GciInterface',
	#superclass : 'ExternalLibrary',
	#instVars : [
		'gsVersionString',
		'gsLibraryPath'
	],
	#classVars : [
		'FfiMutex',
		'GciLastVersionUsed',
		'GemStoneLibraryDirectory'
	],
	#pools : [
		'GciTypes'
	],
	#category : 'GemStoneFFI',
	#package : 'GemStoneFFI'
}

{ #category : 'constants' }
GciInterface class >> GCI_PERFORM_DETACH [
	^ 16r40
]

{ #category : 'constants' }
GciInterface class >> GCI_PERFORM_FLAG_DISABLE_ASYNC_EVENTS [
	^ 2
]

{ #category : 'constants' }
GciInterface class >> GCI_PERFORM_FLAG_ENABLE_DEBUG [
	^ 1
]

{ #category : 'constants' }
GciInterface class >> GCI_PERFORM_FLAG_INTERPRETED [
	^ 16r20
]

{ #category : 'constants' }
GciInterface class >> GCI_PERFORM_FLAG_SINGLE_STEP [
	^ 4
]

{ #category : 'constants' }
GciInterface class >> GCI_PERFORM_noClientUseraction [
	^ 16r10
]

{ #category : 'constants' }
GciInterface class >> OOP_CLASS_BYTE_ARRAY [
	^ 103425
]

{ #category : 'constants' }
GciInterface class >> OOP_CLASS_STRING [

^ 74753
]

{ #category : 'constants' }
GciInterface class >> OOP_CLASS_SYMBOL [

^ 110849
]

{ #category : 'constants' }
GciInterface class >> OOP_NUM_TAG_BITS [
	^3
]

{ #category : 'constants' }
GciInterface class >> OOP_TAG_SMALLINT [
	^2
]

{ #category : 'constants' }
GciInterface class >> OOP_TAG_SPECIAL_MASK [
	^6
]

{ #category : 'library path' }
GciInterface class >> addLibraryPathToSystemPath: aByteString [

"On windows, add the library path to the system PATH so windows can find the vc runtime dll files.
See bug 48680.
Cuis: the VM process environment can only be changed through OSProcess, and only where its process accessor
can write it (#environmentAt:put:). The Windows accessor of OSProcess cannot (WindowsProcess>>environmentAt:put:
exists but sends it to WindowsOSProcessAccessor, which does not implement it), so on Windows this does nothing,
with or without OSProcess. Nothing is lost: the Cuis VM loads the library by its full path, and Windows then
finds libssl and the vcruntime DLLs of the 3.7.6 client libraries in the same folder."
| osp env path accessor |
self isWindows ifFalse: [ ^ self ].
osp := Smalltalk at: #OSProcess ifAbsent: [ ^ self ].
env := osp thisOSProcess.
accessor := (env respondsTo: #processAccessor) ifTrue: [ env processAccessor ] ifFalse: [ nil ].
(accessor notNil and: [ accessor respondsTo: #environmentAt:put: ]) ifFalse: [ ^ self ].
path := (env environmentAt: 'PATH') ifNil: [ '' ].
(path includesSubString: aByteString)
	ifFalse:[
		|ws|
		ws := WriteStream with: path.
		(path notEmpty and: [ path last ~~ $; ]) ifTrue:[ ws nextPut: $;].
		ws nextPutAll: aByteString.
		env environmentAt: 'PATH' put: ws contents .
].
^ self
]

{ #category : 'converting' }
GciInterface class >> asLocalObject: anOopType [

"Answers a local Boolean or Integer if anOopType is a Boolean or SmallInteger from GemStone or 
nil if anOopType is none of those types.
Note: Caller must check for oopNil!"

anOopType == self oopTrue ifTrue:[ ^ true ].
anOopType == self oopFalse ifTrue:[ ^ false ].
anOopType == self oopNil ifTrue:[ ^ nil ].
(self oopIsSmallInt: anOopType) ifTrue:[ ^ self oopToSmallInt: anOopType ].
"We could add code to check for other specials here like SmallDate, SmallTime, etc"
^Object "Easy cases exhausted. Caller needs to call GciTsFetchObjInfo to find out what is it."
]

{ #category : 'library path' }
GciInterface class >> clearLibraryDirectory [ 
	GemStoneLibraryDirectory := nil
]

{ #category : 'composing' }
GciInterface class >> composeCompleteLibraryDirectoryPathForGsVersion: aGsVerString [

|ws sep|
sep := self separator .
ws := WriteStream on: String new.
ws nextPutAll: self libraryDirectory ;
	nextPut: sep ;
	nextPutAll: aGsVerString  ; "3.6.0"
	nextPut: sep ;
	nextPutAll: self vmMemoryModel asString; "32 or 64"
	nextPutAll: 'bit' .
^ws contents
]

{ #category : 'composing' }
GciInterface class >> composeCompleteLibraryPathForGsVersion: aGsVerString [

|ws sep|
sep := self separator .
ws := WriteStream with: (self composeCompleteLibraryDirectoryPathForGsVersion: aGsVerString ).
ws 	nextPut: sep ;
	nextPutAll: (self composeLibraryFileNameForGsVersion: aGsVerString)  .
^ws contents
]

{ #category : 'composing' }
GciInterface class >> composeLibraryFileNameForGsVersion: aVerString [

"Gci Lbraries are named this way:
  libgcirpc-ver1.ver2.ver3-mmodel.ext"
^ self fileNameStem , aVerString, '-', self vmMemoryModel asString, '.', self sharedLibraryExtension
]

{ #category : 'cuis extensions' }
GciInterface class >> composeProductTreeLibraryPathForGsVersion: aGsVerString [
	"Cuis extension (not in PharoGemStoneFFI). The library directly in #libraryDirectory, as in the lib/
	directory of a GemStone server product tree (GemStone64Bit3.7.6-x86_64.Linux/lib). Used by
	#newForGsVersion: when the clientlibs layout (<dir>/<version>/<64>bit/) has no library."
	^ self libraryDirectory , (String with: self separator) , (self composeLibraryFileNameForGsVersion: aGsVerString)
]

{ #category : 'converting' }
GciInterface class >> convertStringToExternalArgOrNull: byteString memoryTracker: tracker [

"Converts a byteString to an external string which can be passed to the FFI as a C string.
Converts empty strings or nils to NULL in C.
For non-empy strings, add the result to tracker so the caller can free the memory when appropriate.
Cuis: #notNil/#notEmpty/#withBlanksTrimmed (Pharo: isNotNil/isNotEmpty/trimBoth); the null is
GsExternalByteString null (Pharo: FFIExternalObject null)."
^(byteString notNil and:[ byteString notEmpty ] ) 
	ifTrue:[tracker add: (GsExternalByteString newFromByteString: byteString withBlanksTrimmed) ]
	ifFalse:[ GsExternalByteString null]
]

{ #category : 'subclassresponsibility' }
GciInterface class >> fileNameStem [

"Gci Lbraries are named this way:
  libgcirpc-ver1.ver2.ver3-mmodel.ext"
^ self subclassResponsibility 
]

{ #category : 'library path' }
GciInterface class >> gemstoneLibraryEnvVarName [
^ 'GEMSTONE_LIB_DIR'
]

{ #category : 'library path' }
GciInterface class >> gemstoneLibraryPathFromEnv [
"Cuis: the environment is read through OSProcess; without it, nil."
| v |
v := (Smalltalk at: #OSProcess ifAbsent: [ ^ nil ]) thisOSProcess environmentAt: self gemstoneLibraryEnvVarName.
^ (v isNil or: [ v isEmpty ]) ifTrue: [ nil ] ifFalse: [ v ]
]

{ #category : 'initialize' }
GciInterface class >> initialize [ 

FfiMutex := Mutex new.
]

{ #category : 'subclassresponsibility' }
GciInterface class >> isThreadSafe [
	^self subclassResponsibility 
]

{ #category : 'cuis extensions' }
GciInterface class >> isWindows [
	"Cuis: Smalltalk platformName (Pharo: Smalltalk os environment platform isWindows)."
	^ Smalltalk platformName = 'Win32'
]

{ #category : 'library path' }
GciInterface class >> libraryDirectory [

"Cuis: there is no file dialog to ask for the directory (and the package runs headless), so when it is
not set and GEMSTONE_LIB_DIR cannot be read, an error is signaled."
GemStoneLibraryDirectory ifNil:[
	(GemStoneLibraryDirectory := self gemstoneLibraryPathFromEnv)  ifNil:[
	^ self error: 'GemStone library directory not set: GciInterface libraryDirectory: ''/path/to/clientlibs''' ].
].
^ GemStoneLibraryDirectory
]

{ #category : 'library path' }
GciInterface class >> libraryDirectory: aDirString [

"Sets the GemStone shared library directory. Subdirectories of this directory will be dotted version names such as 3.6.1, 3.6.2, etc.
Note that this is NOT the same as a $GEMSTONE product tree.
aDirString should not end with a trailing directory separator, which is removed if present.
Cuis: the trailing separators are removed with a loop (Pharo: trimRight:)."
| dir |
dir := aDirString.
[ dir notEmpty and: [ dir last == self separator ] ] whileTrue: [ dir := dir copyFrom: 1 to: dir size - 1 ].
GemStoneLibraryDirectory := dir .
self initialize .
GsSession initialize.
]

{ #category : 'library path' }
GciInterface class >> libraryDirectoryIsSet [

^ GemStoneLibraryDirectory notNil 
]

{ #category : 'instance creation' }
GciInterface class >> newForGsVersion: gsVersionString [

"Cuis: when the clientlibs layout has no library file, the lib/ directory of a product tree is tried
(#composeProductTreeLibraryPathForGsVersion:)."
| result path |
path := self composeCompleteLibraryPathForGsVersion: gsVersionString.
(path asFileEntry exists not and: [ (self composeProductTreeLibraryPathForGsVersion: gsVersionString) asFileEntry exists ])
	ifTrue: [ path := self composeProductTreeLibraryPathForGsVersion: gsVersionString ].
result := self new gsVersionString: gsVersionString ; gsLibraryPath: path .
"Windows needs this ext line. See bug 48680"
"Do this after the above code so the library file is verified to exist."
self addLibraryPathToSystemPath: path asFileEntry parent pathName . 
^result
]

{ #category : 'constants' }
GciInterface class >> oopFalse [
	^ 12
]

{ #category : 'constants' }
GciInterface class >> oopIllegal [
	^ 1
]

{ #category : 'converting' }
GciInterface class >> oopIsSmallInt: anOopType [

"GciInterface oopIsSmallInt: 5330"
^  self OOP_TAG_SMALLINT == (anOopType bitAnd: self OOP_TAG_SPECIAL_MASK)

]

{ #category : 'constants' }
GciInterface class >> oopNil [
	^ 20
]

{ #category : 'converting' }
GciInterface class >> oopToSmallInt: anOopType [

"GciInterface oopToSmallInt: 5330
Fix (not in PharoGemStoneFFI): an OopType is unsigned, so a negative SmallInteger has its top bit set and
is made negative before the shift."
| signed |
^ (self oopIsSmallInt: anOopType)
 ifTrue:[
	signed := anOopType >= (1 bitShift: 63) ifTrue: [ anOopType - (1 bitShift: 64) ] ifFalse: [ anOopType ].
	signed bitShift: self OOP_NUM_TAG_BITS negated ]
ifFalse:[ anOopType error: 'receiver is not a GemStone SmallInteger']

]

{ #category : 'constants' }
GciInterface class >> oopTrue [
	^ 268
]

{ #category : 'initialize' }
GciInterface class >> resetFfiMethods [
	"Reset the FFI methods to their non-compiled form to force them to be reinitialised with the current library version.
	Cuis: a callout method keeps the address of its C function in its ExternalLibraryFunction (the first literal)
	once called; making that address null makes the next call look the function up again, in the library of
	its receiver. Pharo puts the uncompiled ffiCall: methods back. Pharo also writes to Stdio, which Cuis has not."

	Transcript newLine; show: 'GciInterface: resetFfiMethods' .
	GciInterface withAllSubclassesDo: [ :cls |
		cls methodsDo: [ :cm | | lit |
			cm numLiterals > 0 ifTrue: [
				lit := cm literalAt: 1.
				((lit isKindOf: ExternalFunction) and: [ lit getHandle notNil ]) ifTrue: [ lit getHandle beNull ] ] ] ].

]

{ #category : 'convenience' }
GciInterface class >> separator [ 

"Cuis: #isWindows (Pharo: Smalltalk os environment platform isWindows)."
^ self isWindows ifTrue:[  $\ ] ifFalse:[ $/ ]

]

{ #category : 'convenience' }
GciInterface class >> sharedLibraryExtension [
"Cuis: Smalltalk platformName (Pharo: Smalltalk os environment platform)."
| plat |
plat := Smalltalk platformName .
plat = 'Win32' ifTrue:[ ^ 'dll' ].
plat = 'Mac OS' ifTrue:[ ^ 'dylib' ].
plat = 'unix' ifTrue:[ ^ 'so' ].
self error: 'unknown platform'
]

{ #category : 'convenience' }
GciInterface class >> vmMemoryModel [
	"Cuis: Smalltalk wordSize (Pharo: Smalltalk vm is64bit)."
	^Smalltalk wordSize = 8 ifTrue:[ 64 ] ifFalse:[ 32 ]
]

{ #category : 'private' }
GciInterface >> checkFfiLibraryVersion [
"Check the current library version loaded.
If it is different to the receiver's, reset the ffi methods."

	(gsVersionString = GciLastVersionUsed) ifFalse:
		[ self class resetFfiMethods.
		GciLastVersionUsed := gsVersionString ]
]

{ #category : 'converting' }
GciInterface >> convertStringToExternalArgOrNull: byteString memoryTracker: tracker [

"Converts a ByteString to an external address"
^self class convertStringToExternalArgOrNull: byteString memoryTracker: tracker
]

{ #category : 'cuis extensions' }
GciInterface class >> ffiMutex [
	"The mutex of every GCI call (#ffiDo:), for GsSessionGuard, which is not a GciInterface."
	^ FfiMutex
]

{ #category : 'accessing' }
GciInterface >> ffiDo: aBlock [ 
	"Evaluate aBlock within the FFI mutex, ensuring that multiple processes don't simultaneously attempt to make calls with different versions"

	^ FfiMutex critical:
		[ self checkFfiLibraryVersion.
		aBlock value ]

]

{ #category : 'accessing' }
GciInterface >> gsLibraryPath [
	^ gsLibraryPath
]

{ #category : 'accessing' }
GciInterface >> gsLibraryPath: aByteString [
"aByteString is expected to be the full path to the gci library and must exist.
Cuis: FileEntry>>exists (Pharo: File isFile:); the path also becomes the name of the ExternalLibrary (the
module the callouts run against)."
	aByteString asFileEntry exists
		ifFalse:[^ FileDoesNotExistException new signal: 'GemStone library not found: ' , aByteString] .
	gsLibraryPath := aByteString .
	name := aByteString asUtf8BytesOrByteString.
	handle := ExternalAddress new.

]

{ #category : 'accessing' }
GciInterface >> gsVersionString [
	^ gsVersionString
]

{ #category : 'accessing' }
GciInterface >> gsVersionString: anObject [
	gsVersionString := anObject
]

{ #category : 'cuis extensions' }
GciInterface >> initialize [
	"Cuis: ExternalLibrary>>initialize takes the module name from the class (#moduleName); here it comes
	from #gsLibraryPath:, per instance."
	handle := ExternalAddress new
]

{ #category : 'accessing' }
GciInterface >> isThreadSafe [
	^self class isThreadSafe 
]
