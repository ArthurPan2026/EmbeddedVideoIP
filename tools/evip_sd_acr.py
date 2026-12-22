"""CTS 7-29 and 7-30 SD vectors. Separate from legacy VGA comparisons."""
from dataclasses import replace
import evip_long as runner
from validate_cts730_model import validate_one

names=[]
for rate in (48000,32000,44100,88200,96000,176400,192000):
    name=f"tb_evip_sd_{rate}"
    base=runner.benches["tb_hdmi_cts730_vic1_48k_2s_phase"]
    assert base.sources[-1].endswith("tb_hdmi_cts730_measure.sv")
    runner.benches[name]=replace(base,name=name,top=name,sources=(*base.sources[:-1],"tools/tb_evip_sd_acr.sv"))
    names.append(name)

if __name__=="__main__":
    import sys
    for name in sys.argv[1:] or names:
        assert name in names
        runner.run(name)
        print(validate_one(runner.base,name)["result"],flush=True)
