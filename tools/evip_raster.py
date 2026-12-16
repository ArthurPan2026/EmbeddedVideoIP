"""Run full frame RX tests using the separately measured frequency points."""
import json
import os
import subprocess
from pathlib import Path
from evip_frequency import ROOT

out=ROOT/"build/r40-frequency"
env=dict(os.environ,TMPDIR=str(out))
v=ROOT/"build/r40-verilator/pkg/verilator/bin/verilator"
hdl=ROOT/"ip/video_pipeline_1_0/hdl"
with (out/"raster_compile.log").open("w") as log:
    subprocess.run([v,"--binary","--timing","-Wno-fatal","-CFLAGS","-std=c++20","--top-module","tb_evip_raster",
        *(hdl/(n+".sv") for n in ("evip_modes","hdmi_bch_ecc","hdmi_tmds_video_encoder","evip_rx_decode","evip_rx_stream")),
        ROOT/"tools/tb_evip_raster.sv"],cwd=out,env=env,stdout=log,stderr=subprocess.STDOUT,check=True)
catalog=json.loads((ROOT/"contracts/video_modes.json").read_text())
timings={vic:catalog["timings"][name] for _,vic,name,*_ in catalog["formats"]}
points=json.loads((out/"frequency.json").read_text())
with (out/"raster.log").open("w") as log:
    for r in points:
        vic=r["vic"]
        _,w,hf,hw,ht,h,vf,vw,vt,pol=timings[vic]
        args=dict(vic=vic,half=round(5e11/r["target_hz"]),w=w,h=h,hs=w+hf,he=w+hf+hw,ht=ht,
                  vs=h+vf,ve=h+vf+vw,vt=vt,pol=pol)
        subprocess.run([out/"obj_dir/Vtb_evip_raster",*(f"+{k}={n}" for k,n in args.items())],
                       cwd=out,stdout=log,stderr=subprocess.STDOUT,check=True,timeout=120)
        print("Checked",vic,args["half"],flush=True)
