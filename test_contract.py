"""Deterministic host model of source's security gates; does not execute AVFoundation."""
import unittest
class Model:
    def __init__(self): self.phase='off'; self.connected=True; self.foreground=True; self.permission=True; self.input='watch-in'; self.output='watch-out'; self.heard=False; self.expected=None
    def arm(self,i='watch-in',o='watch-out'):
        self.phase='armed' if (i and o and self.connected and self.foreground and self.permission) else 'failed'; self.expected=(i,o)
    def event(self,kind):
        if kind=='complete': self.phase='off'; return
        if kind=='find' and self.phase=='armed' and self.connected and self.foreground: self.phase='opening'
    def route(self):
        if self.phase=='opening' and (self.input,self.output)==self.expected and self.connected and self.foreground: self.phase='listening'
    def timeout(self):
        if self.phase=='opening': self.phase='failed'
        elif self.phase=='listening': self.phase='speaking' if self.heard and (self.input,self.output)==self.expected else 'failed'
        elif self.phase=='speaking': self.phase='off'
    def signal(self):
        if self.phase=='listening': self.heard=True
    def interrupt(self): self.phase='off'
class Contract(unittest.TestCase):
    def test_event_requires_opt_in(self):
        m=Model();m.event('find');self.assertEqual(m.phase,'off')
    def test_denial(self):
        m=Model();m.permission=False;m.arm();m.event('find');self.assertEqual(m.phase,'failed')
    def test_wrong_output_no_record(self):
        m=Model();m.arm();m.output='iphone';m.event('find');m.route();m.timeout();self.assertEqual(m.phase,'failed')
    def test_wrong_input_no_record(self):
        m=Model();m.arm();m.input='iphone';m.event('find');m.route();m.timeout();self.assertEqual(m.phase,'failed')
    def test_no_voice_no_tts(self):
        m=Model();m.arm();m.event('find');m.route();m.timeout();self.assertEqual(m.phase,'failed')
    def test_good_one_shot(self):
        m=Model();m.arm();m.event('find');m.route();m.signal();m.timeout();self.assertEqual(m.phase,'speaking');m.timeout();m.event('find');self.assertEqual(m.phase,'off')
    def test_cancel_during_open(self):
        m=Model();m.arm();m.event('find');m.event('complete');m.route();self.assertEqual(m.phase,'off')
    def test_interrupt_stops_listening(self):
        m=Model();m.arm();m.event('find');m.route();m.interrupt();m.signal();m.timeout();self.assertEqual(m.phase,'off')
    def test_wrong_watch(self):
        m=Model();m.arm();m.connected=False;m.event('find');self.assertNotEqual(m.phase,'opening')
    def test_background(self):
        m=Model();m.foreground=False;m.arm();m.event('find');self.assertEqual(m.phase,'failed')
if __name__=='__main__': unittest.main()
