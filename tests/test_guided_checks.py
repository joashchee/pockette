import importlib.util, pathlib, unittest
spec = importlib.util.spec_from_file_location("gc", pathlib.Path(__file__).parent.parent / "tools/spike/guided-checks.py")
gc = importlib.util.module_from_spec(spec); spec.loader.exec_module(gc)

HEADER = """Input driver version is 1.0.1
Supported events:
  Event type 3 (EV_ABS)
    Event code 0 (ABS_X)
      Value      0
      Min    -1800
      Max     1800
    Event code 16 (ABS_HAT0X)
      Value      0
      Min       -1
      Max        1
"""
DEVICES = '''I: Bus=0019 Vendor=0001 Product=0001 Version=0100
N: Name="gpio-keys-vol"
H: Handlers=kbd event0

I: Bus=0019 Vendor=0001 Product=0001 Version=0100
N: Name="r36s_Gamepad"
H: Handlers=kbd event1 js0
'''
class T(unittest.TestCase):
    def test_event(self):
        self.assertEqual(gc.parse_event("Event: time 1.2, type 1 (EV_KEY), code 304 (BTN_SOUTH), value 1"), ("EV_KEY", 304, "BTN_SOUTH", 1))
        self.assertIsNone(gc.parse_event("Event: time 1.2, -------------- SYN_REPORT ------------"))
    def test_ranges_and_classify(self):
        rg = gc.parse_ranges(HEADER)
        self.assertEqual(rg["ABS_X"], (-1800, 1800)); self.assertEqual(rg["ABS_HAT0X"], (-1, 1))
        self.assertIn("ABS_X -", gc.classify(("EV_ABS", 0, "ABS_X", -1700), rg, "abs"))
        self.assertIsNone(gc.classify(("EV_ABS", 0, "ABS_X", 300), rg, "abs"))          # stick noise is not a press
        self.assertIn("BTN_SOUTH", gc.classify(("EV_KEY", 304, "BTN_SOUTH", 1), rg, "key"))
        self.assertIsNone(gc.classify(("EV_KEY", 304, "BTN_SOUTH", 0), rg, "key"))      # a release is not a press
        self.assertIsNone(gc.classify(("EV_KEY", 304, "BTN_SOUTH", 1), rg, "abs"))      # a button is not a stick direction
        self.assertIn("ABS_HAT0X +", gc.classify(("EV_ABS", 16, "ABS_HAT0X", 1), rg, "any"))
    def test_devices(self):
        d = gc.parse_input_devices(DEVICES)
        self.assertEqual(d["r36s_Gamepad"], "event1"); self.assertEqual(d["gpio-keys-vol"], "event0")
    def test_tone(self):
        w = gc.tone_wav(gc.CUES["done"])
        self.assertTrue(w.startswith(b"RIFF")); self.assertGreater(len(w), 10000)
    def test_report(self):
        r = gc.Report(); r.sec("x"); r.add("PASS", "a", "b")
        self.assertTrue(r.text(["# h"]).rstrip().endswith("end"))
if __name__ == "__main__": unittest.main()
