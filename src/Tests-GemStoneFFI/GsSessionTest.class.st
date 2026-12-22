"
Cuis: the tests of PharoGemStoneFFI. Adapted: the user and password come from the test configuration
(GemStoneFFITestCase class comment; Pharo: the literals DataCurator/swordfish); ByteString is String; the
sessions do not keep their gem logs (#newLoggedInSession) and #testKeepGemLog puts removeGemLogOnExit back, so
the tests leave no files on the stone's host; #testForkAndDetach has no time limit (Cuis' TestCase has no
timeLimit:); #testLoginWithSpaces no longer assigns the class variable host.
"
Class {
	#name : 'GsSessionTest',
	#superclass : 'GemStoneFFITestCase',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}

{ #category : 'instance creation' }
GsSessionTest class >> newLoggedInSession [

"Cuis: user and password from the configuration; no keepGemLog (nothing left on the stone's host)."
^ self newSession loginWithGsUser: self userName password: self password ; yourself 

]

{ #category : 'instance creation' }
GsSessionTest class >> newSession [

"Cuis: made safe before its login when GemStoneFFITestCase safe (#applySafety:)."
^ self applySafety: (GsSession newForGsVersion: self gsVersion threadSafe: true stone: self stone host: self host netldi: self netldi)
]

{ #category : 'tests' }
GsSessionTest >> buildStringForSessionId: id [

"Build a string to be executed by session 2. This code will wait for up to 60 seconds for the session with the given id to exit.
It will then return the value of the shared counter, which should be 30."
| ws |
ws := WriteStream on: String new.
ws 
	nextPutAll: '| end delay result |' ; lf ;
	nextPutAll: 'end := DateTime now addSeconds: 60.' ; lf ;
	nextPutAll: 'delay := Delay forMilliseconds: 250.' ; lf ;
	nextPutAll: '[System currentSessions includesIdentical: ' ; nextPutAll: id asString ; nextPutAll: ' ] whileTrue:[' ; lf ;
	nextPutAll: ' DateTime now > end ifTrue:[ ^ false asString ].' ; lf ;
	nextPutAll: 'delay wait.' ; lf ;
	nextPutAll: '].' ; lf ;
	nextPutAll: 'result := System sharedCounter: 1.' ; lf ;
	nextPutAll: 'GsFile gciLogServer: (''result was '', result asString) . ' ; lf ;
	nextPutAll: '^ result' .
^ ws contents
	
		
]

{ #category : 'tests' }
GsSessionTest >> doTestForkAndDetachWith: ses1 and: ses2 [

"Test fork and detach. session 1 is forked and increments a shared counter in the server 30 times, sleeping 500 ms 
 after each increment. session 2 waits for session 1 to exit and verifies the counter value is 30.
Test takes approx 15 seconds depending on network speed and stone loading."
| ses1id ses1str ses2str r1 r2 |
ses1str := '| delay |
System sharedCounter: 1 setValue: 0 .
delay := Delay forMilliseconds: 500.
30 timesRepeat:[
  System sharedCounter: 1 incrementBy: 1 .
  delay wait
].
System logout' .
ses1id := ses1 gemSessionId .
ses2str := self buildStringForSessionId: ses1id .
r1 := ses1 executeStringAndDetachNb: ses1str.
ses1 logoutNbNoError .
r2 := ses2 executeString: ses2str.
self assert: r2 equals: 30 .
^ self



]

{ #category : 'tests' }
GsSessionTest >> testForkAndDetach [
|ses1  ses2  |
"Cuis: no timeLimit: in Cuis' TestCase. self timeLimit: 1 minute." "this test takes awhile"
ses1 := self class newLoggedInSession .
ses2 := self class newLoggedInSession .
[ self doTestForkAndDetachWith: ses1 and: ses2 ] 
	ensure:[ ses1 logoutNbNoError. ses2 logoutNbNoError ] .
^ self

]

{ #category : 'tests' }
GsSessionTest >> testGemLogFileContents [

| s |
s := self class newLoggedInSession.
"Cuis: String (Pharo: ByteString)."
[ | tmp | self assert: (tmp := s gemLogFileNameContents) class identicalTo: String ] 
	ensure:[ s logoutNbNoError ].
^ self

]

{ #category : 'tests' }
GsSessionTest >> testGemLogFileName [

| s |
s := self class newLoggedInSession.
"Cuis: String (Pharo: ByteString)."
[ | tmp | self assert: (tmp := s gemLogFileName) class identicalTo: String ] 
	ensure:[ s logoutNbNoError ].
^ self

]

{ #category : 'tests' }
GsSessionTest >> testGemProcessId [

| s |
s := self class newLoggedInSession.
[ | tmp | self assert: (tmp := s gemProcessId) isInteger ] ensure:[ s logoutNbNoError ].
^ self

]

{ #category : 'tests' }
GsSessionTest >> testGemSessionId [

| s |
s := self class newLoggedInSession.
[ | tmp | self assert: (tmp := s gemSessionId) isInteger ] ensure:[ s logoutNbNoError ].
^ self

]

{ #category : 'tests' }
GsSessionTest >> testGetNbCallStatus [
|s r|
s := self class newSession .
self assert: (s loginWithGsUser: self class userName password: self class password);
		assert: s isLoggedIn.
[ |delay res|
	delay := Delay forMilliseconds: 100.
	self assert: (s executeStringNb: 'System sleep: 3. true').
	[ res := s getNbCallStatusWithMaxDelay: 0 ] whileFalse:[ delay wait ].
	self assert: res.
  r := s blockAndFetchNbResult. 
] ensure:[ s logout ].
self assert: r.
^self
]

{ #category : 'tests' }
GsSessionTest >> testHelloWorld [
|s r|
s := self class newSession .
self assert: s class identicalTo: GsSession.
self assert: (s loginWithGsUser: self class userName password: self class password).
[ r := s executeStringAndFetchResultString: '''Hello, World!''' ] ensure:[ s logout ].
self assert: r equals: 'Hello, World!'.
^self
]

{ #category : 'tests' }
GsSessionTest >> testHelloWorldNb [
|s r|
s := self class newSession .
self assert: s class identicalTo: GsSession.
self assert: (s loginWithGsUser: self class userName password: self class password).
[ self assert: (s executeStringNb: '''Hello, World!''').
  r := s blockAndFetchNbResult. ] ensure:[ s logout ].
self assert: r equals: 'Hello, World!'.
^self
]

{ #category : 'tests' }
GsSessionTest >> testKeepGemLog [

| s |
s := self class newLoggedInSession.
"Cuis: removeGemLogOnExit is put back to true, so the test leaves no gem log on the stone's host."
[ | tmp| self assert: (tmp := s keepGemLog). s executeString: 'System removeGemLogOnExit: true. true' ] ensure:[ s logoutNbNoError ].
^ self

]

{ #category : 'tests' }
GsSessionTest >> testLogin [

|sess|
sess := self class newSession .
self 
	assert: (sess loginWithGsUser: self class userName password: self class password) ;
	assert: sess isLoggedIn ;
	assert: sess logout .
^self

]

{ #category : 'tests' }
GsSessionTest >> testLoginWithSpaces [

"Test issue 5: login with leading and trailing spaces"

| stn hst nldi sess |
stn := '  ', self class stone, '  '.
"Fix (not in PharoGemStoneFFI): the class variable host is no longer assigned here."
hst := '  ', self class host, '  '.
nldi := ' ', self class netldi, ' '.

"Cuis: made safe before its login when GemStoneFFITestCase safe (#applySafety:)."
sess := self class applySafety: (GsSession 
	newForGsVersion: self class gsVersion 
	threadSafe: true 
	stone: stn
	host: hst
	netldi: nldi).
[ self
	assert: sess class identicalTo: GsSession ;
	assert: (sess loginWithGsUser: self class userName password: self class password) 
] ensure:[ sess ifNotNil:[ sess logoutNbNoError ] ].
	
^ self

]

{ #category : 'tests' }
GsSessionTest >> testLogoutError [
"test issue 12"
|sess|
sess := self class newSession .
self should:[ sess logout ] raise: Error.
^self

]

{ #category : 'tests' }
GsSessionTest >> testLogoutWhenNotLoggedIn [
|sess|
sess := self class newSession .
self should:[sess logout] raise: Error .
^self

]

{ #category : 'tests' }
GsSessionTest >> testVersion [

|sess fullVerFromGci verFromGci verFromTestInit |
sess := self class newSession .
fullVerFromGci := sess gciVersionString .
verFromTestInit := self class gsVersion .
self 
	assert: (fullVerFromGci isKindOf: String) ; "Cuis: String (Pharo: ByteString)"
	assert: (sess isKindOf: GsSession).
verFromGci := (ReadStream on: fullVerFromGci) upTo: Character space .
self assert: verFromGci equals: verFromTestInit .
^ self	

		
]
