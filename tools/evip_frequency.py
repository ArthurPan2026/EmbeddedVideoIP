"""8-20 test points and digital frequency monitor regression."""
import json
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# Independent total counts, frame-rate family and expected DRP band.
TIMINGS = {1:(800,525,60,1),2:(858,525,60,1),3:(858,525,60,1),
           17:(864,625,50,1),18:(864,625,50,1),4:(1650,750,60,2),
           19:(1980,750,50,2),16:(2200,1125,60,3),34:(2200,1125,30,2)}
LIMITS = {50:(49.75,50.25),60:(59.64,60.30),30:(29.82,30.15)}


def main(out):
    out.mkdir(exist_ok=True, parents=True)
    src = ROOT/"ip/video_pipeline_1_0/hdl/evip_rx_phy.sv"
    bench = ROOT/"tools/tb_evip_frequency.sv"
    subprocess.run(["iverilog","-g2012","-i","-s","tb_evip_frequency","-o","monitor",src,bench],
                   cwd=out,check=True)
    catalog = json.loads((ROOT/"contracts/video_modes.json").read_text())
    rows = []
    for _,vic,name,*_ in catalog["formats"]:
        h,v,family,band = TIMINGS[vic]
        t = catalog["timings"][name]
        if (t[4],t[8]) != (h,v):
            raise ValueError(name)
        for rate in LIMITS[family]:
            target = round(h*v*rate)
            half = round(5e11/target)
            actual = 5e11/half
            result = subprocess.check_output(["vvp","monitor",f"+half={half}"],text=True,cwd=out,timeout=40)
            khz,selected = map(int,re.findall(r"DETECT\s+(\d+)\s+(\d+)",result)[0])
            if abs(actual/target-1)>0.0005 or abs(khz-actual/1000)>1.1 or selected!=band:
                raise ValueError((vic,rate,actual,target,result))
            rows.append(dict(vic=vic,frame_hz=rate,target_hz=target,simulated_hz=actual,
                             measured_khz=khz,band=band,derived_half_rate=family==30))
    if len({(r["vic"],r["frame_hz"]) for r in rows})!=18:
        raise ValueError("Missing test points")
    (out/"frequency.json").write_text(json.dumps(rows,indent=2))
    print("FREQUENCY_MONITOR_PASS",len(rows))


if __name__=="__main__":
    main(Path(sys.argv[1]))
