"""Independent checks of the four initial EDID banks carried by the RTL."""
from pathlib import Path
import re
import json

root = Path(__file__).resolve().parents[1]
profile = json.loads((root/"contracts/hdmi_sink_cts.json").read_text())
import subprocess
import tempfile
hdl = root/"ip/video_pipeline_1_0/hdl"
import sys
if len(sys.argv) == 2:
    log = Path(sys.argv[1]).read_text()
else:
    with tempfile.TemporaryDirectory(dir=root/"build") as tmp:
        def run(*argv):
            return subprocess.check_output(argv, cwd=tmp, text=True, stderr=subprocess.STDOUT)
        run("xvlog", "-sv", hdl/"evip_modes.sv", hdl/"evip_rx_edid.sv", root/"tools/tb_evip_edid_rom.sv")
        run("xelab", "tb_evip_edid_rom", "-s", "edid")
        log = run("xsim", "edid", "-runall")
roms = {int(i): bytes.fromhex(h)[::-1] for i,h in re.findall(r"EDID_ROM\s+(\d+)\s+([0-9a-fA-F]{512})", log)}
assert set(roms)==set(range(4)), log
base = roms[0][:128]
assert all(r[:128]==base for r in roms.values())
extensions = [roms[i][128:] for i in range(4)]
assert base[:8]==bytes.fromhex("00ffffffffffff00") and base[18:20]==bytes([1,3])
assert len(base)==128 and sum(base)%256==0 and base[126]==1
assert base[20]&128 and base[24]&2
assert all(base[i:i+2]==bytes([1,1]) for i in range(38,54,2))
d = base[54:72]
h = d[2]+((d[4]>>4)<<8)
v = d[5]+((d[7]>>4)<<8)
ht = h+d[3]+((d[4]&15)<<8)
vt = v+d[6]+((d[7]&15)<<8)
assert (h,v,ht,vt)==(1920,1080,2200,1125)
width_mm = d[12] + ((d[14] >> 4) << 8)
height_mm = d[13] + ((d[14] & 15) << 8)
assert width_mm and height_mm
assert 95 * 16 * height_mm <= 100 * 9 * width_mm <= 105 * 16 * height_mm
assert (width_mm, height_mm) == (10 * base[21], 10 * base[22])
assert d[8:12]==bytes([88,44,0x45,0]) and d[17]==0x1e
assert int.from_bytes(d[:2],"little")*10000 == ht*vt*60
limits = base[90:108]
assert limits[:5] == bytes.fromhex("000000fd00")
vmin, vmax, hmin, hmax, max_clock = limits[5:10]


def check_range(label, clock, horizontal, vertical):
    if not (vmin * horizontal * vertical <= clock <= vmax * horizontal * vertical
            and hmin * 1000 * horizontal <= clock <= hmax * 1000 * horizontal
            and clock <= max_clock * 10_000_000):
        raise ValueError(f"{label} exceeds EDID range {limits.hex()}")


check_range("preferred DTD", int.from_bytes(d[:2], "little") * 10000, ht, vt)
assert base[35:38] == bytes.fromhex("200000"), "Only established VGA is supported"
catalog = json.loads((root / "contracts/video_modes.json").read_text())
for _, vic, timing, *_ in catalog["formats"]:
    fields = dict(zip(catalog["timing_fields"], catalog["timings"][timing], strict=True))
    check_range(f"VIC {vic}", catalog["clock_hz"][fields["clock"]],
                fields["h_total"], fields["v_total"])

for i,e in enumerate(extensions):
    audio, ycc = i<2, i%2==0
    assert len(e)==128 and sum(e)%256==0 and e[0:2]==bytes([2,3])
    assert e[3]&48==(48 if ycc else 0)
    assert bool(e[3]&64)==audio
    pos=4
    blocks={}
    while pos<e[2]:
        tag,size=divmod(e[pos],32)
        assert tag not in blocks and size and pos+size<e[2]
        blocks[tag]=e[pos+1:pos+1+size]
        pos+=size+1
    assert pos==e[2] and not any(e[pos:127])
    assert set(blocks)==({1,2,3,4} if audio else {2,3}), "Review optional EDID capabilities"
    assert set(x&127 for x in blocks[2])==set(profile["required_vics"])
    assert len(blocks[2]) == len(catalog["formats"])
    assert blocks[2][0]==0x90 and blocks[3]==bytes.fromhex("030c001000")
    assert sum(bool(x & 128) for x in blocks[2])==1
    if audio:
        rates = (32000, 44100, 48000, 88200, 96000, 176400, 192000)
        mask = sum(1 << rates.index(rate) for rate in profile["required_audio_rates"])
        assert blocks[1]==bytes([9,mask,7]) and blocks[4]==bytes([1,0,0])
    else:
        assert 1 not in blocks and 4 not in blocks
print("EDID_PROFILE_PASS: 4 profiles, paired YCC, preferred DTD, timing ranges, SVD, VSDB, LPCM, checksums")
