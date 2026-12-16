import sys
import unittest
from pathlib import Path
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[2]/"tools"))
from evip_board import cable_edid, SD_STEPS


class CableEdidTests(unittest.TestCase):
    def setUp(self):
        image = bytearray(256)
        image[:8] = bytes.fromhex("00ffffffffffff00")
        image[126:130] = bytes([1, 5, 2, 3])
        image[131] = 0x30
        image[255] = 251-image[131]
        self.image = image
        self.rom = Mock()
        self.rom.read_text.return_value = "EDID_ROM 0 " + image[::-1].hex()

    def record(self, flags=0x1000 | 1200, counts=(1,1,2,3,3)):
        scans = iter(counts)
        text = ""
        for mode in SD_STEPS:
            text += f"STEP {mode} 0\n"
            if mode[0].isdigit():
                status = 0xdd000000 | next(scans)<<16 | flags
                text += ("DDC " + (self.image + status.to_bytes(4, "little")).hex()+"\n")*2
        log = Mock()
        log.read_text.return_value = text
        return log

    def test_hpd(self):
        self.assertEqual(len(cable_edid(self.record(), self.rom)), 5)
        with self.assertRaisesRegex(ValueError, "transaction count"):
            cable_edid(self.record(counts=(1,1,1,2,2)))

    def test_required_colors(self):
        for bits in (0,0x10,0x20):
            self.image[131]=bits
            self.image[255]=251-bits
            with self.assertRaisesRegex(ValueError,"paired YCbCr"):
                cable_edid(self.record())

    def test_duplicate_corruption(self):
        self.image[20] ^= 1
        with self.assertRaisesRegex(ValueError, "checksum"):
            cable_edid(self.record())
        self.image[127] -= 1
        with self.assertRaisesRegex(ValueError, "differs"):
            cable_edid(self.record(), self.rom)

    def test_invalid_status(self):
        for flags in (1200, 0x3000|1200, 0x1000|999):
            with self.subTest(flags=flags), self.assertRaisesRegex(ValueError, "NACK"):
                cable_edid(self.record(flags))
