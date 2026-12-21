`timescale 1ns/1ps
// Check every pixel, line and frame against a second implementation.
// A reset discards a partial raster between two complete VGA timing frames.
module tb_frames;
    bit clk, resetn;
    reg [7:0] vic;
    reg [23:0] rgb;
    wire [23:0] converted;
    wire active,hblank,vblank,hs,vs,field;
    hdmi_video_timing_gen raster(clk,resetn,1'b1,4'd0,active,hblank,vblank,hs,vs,field);
    hdmi_rgb_quantization color(vic,rgb,converted);
    always #5 clk=!clk;
    integer frame_no,x,y,cycles,active_pixels,active_line;
    reg [31:0] stimulus, digest;
    reg [23:0] ref_pixel;
    function automatic [7:0] limited(input [7:0] v);
        limited=16+(219*v+127)/255;
    endfunction
    function automatic [31:0] crc32(input [31:0] prior,input [23:0] value);
        integer k;
        reg [31:0] acc;
        begin
            acc=prior ^ {8'd0,value};
            for(k=0;k<24;k=k+1)
                acc=(acc>>1)^((acc[0])?32'hedb88320:32'd0);
            crc32=acc;
        end
    endfunction
    initial begin
        resetn=0;rgb=0;vic=1;cycles=0;
        for(frame_no=1;frame_no<=2;frame_no++)begin
            if(frame_no==2)begin
                repeat(805) @(negedge clk);
                cycles=cycles+805;
                resetn=0;
            end
            repeat(3) @(negedge clk);
            cycles=cycles+3; resetn=1;
            // Range conversion is independent of the timing generator.
            vic=(frame_no==1)?8'd1:8'd16;
            active_pixels=0;
            digest=32'hffffffff;
            stimulus=32'hffffffff;
            for(y=0;y<525;y++)begin
                active_line=0;
                for(x=0;x<800;x++)begin
                    rgb={x[7:0],y[7:0],(x[7:0]^y[7:0])};
                    #1;
                    if({active,hblank,vblank,hs,vs,field} !==
                       {(x<640 && y<480),(x>=640),(y>=480),
                        !(x>=656 && x<752),!(y>=490 && y<492),1'b0})
                        $fatal(1,"timing frame=%0d x=%0d y=%0d",frame_no,x,y);
                    if(active)begin
                        ref_pixel=vic==1?rgb:{limited(rgb[23:16]),limited(rgb[15:8]),limited(rgb[7:0])};
                        if(converted!==ref_pixel)
                            $fatal(1,"pixel frame=%0d x=%0d y=%0d",frame_no,x,y);
                        active_line++; active_pixels++;
                        stimulus=crc32(stimulus,rgb);
                        digest=crc32(digest,converted);
                    end
                    @(negedge clk); cycles++;
                end
                if(active_line!=((y<480)?640:0)) $fatal(1,"line length y=%0d",y);
            end
            if(active_pixels!=307200 || active!==1) $fatal(1,"frame length");
            $display("SAMPLE2 pixel %0d %0d %0d %b %b %b",
                     frame_no-1,frame_no,cycles,{vic,~stimulus},active_pixels,~digest);
        end
        $display("END2 pixel 2");
        $display("FRAMES_PASS frames=2 active_per_frame=307200");
        $finish;
    end
    initial #9000000 $fatal(1,"timeout");
endmodule
