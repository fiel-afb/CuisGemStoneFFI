"
Cuis: signaled by GemStoneFFITestCase>>skip: to end a test as skipped (Cuis' SUnit has no skip). Not an Error, so
the handlers of a test do not catch it; GemStoneFFITestCase>>runSkippable: does, and records the test in
GemStoneFFITestCase class>>skipped.
"
Class {
	#name : 'GemStoneFFITestSkip',
	#superclass : 'Exception',
	#category : 'Tests-GemStoneFFI',
	#package : 'Tests-GemStoneFFI'
}
