`timescale 1ns/1ps
module audio_controller #(parameter integer CLOCK_HZ=20000000)(
    input clk, resetn,
    input [1:0] event_code,
    output reg audio_out
);
    // One music tick per simulated cycle, 3200 Hz on hardware.
`ifdef SYNTHESIS
    localparam DIV = CLOCK_HZ/3200;
`else
    localparam DIV = 1;
`endif
    reg [15:0] divider;
    reg [1:0] last, prefix;
    reg playing;
    reg [3:0] step;
    reg [9:0] beat;
    reg [15:0] lead, effect;
    reg [2:0] fx;
    reg [12:0] age;
    reg [14:0] noise;

    reg [15:0] pitch;
    // Two short phrases with a held answer and rests.
    always @* begin
        case(step)
            0, 8: pitch=5358;
            1, 5, 11: pitch=6751;
            2, 10: pitch=8030;
            4: pitch=9011;
            6, 12: pitch=6013;
            9: pitch=7152;
            14: pitch=5358;
            default: pitch=0;
        endcase
    end
    function signed [8:0] triangle;
        input [15:0] angle;
        begin
            triangle = angle[15] ? 127-angle[14:7] : angle[14:7]-128;
        end
    endfunction
    // Short attack and a longer decay for each note.
    wire signed [8:0] envelope = beat<64 ? beat : beat<832 ? (832-beat)/12 : 0;
    wire signed [17:0] melody = triangle(lead)*envelope;
    wire signed [9:0] theme = melody >>> 8;
    wire signed [9:0] music = playing && pitch!=0 ?
        (fx==0 ? theme : (theme >>> 2)) : 0;

    // Rising two-tone bite, three-tone bonus and descending crash.
    wire [1:0] index = fx==3 ? 3-age[9:8] : age[9:8];
    wire [15:0] chime = index==0 ? 5358 : index==1 ? 6751 : index==2 ? 8030 : 10716;
    wire [15:0] sweep = fx==1 ? (age<128 ? 8030 : 12026) :
                        fx==4 ? (age<160 ? 8030 : age<320 ? 10716 : 13502) :
                        fx==5 ? 8000-age*4 : chime;
    wire [12:0] duration = fx==1 ? 384 : fx==4 ? 576 : fx==5 ? 1500 : 1024;
    wire [8:0] remaining = duration-age>255 ? 255 : duration-age;
    wire signed [9:0] gain = age<16 ? age*6 :
        remaining<96 ? remaining : 96;
    wire signed [18:0] tone = triangle(effect)*gain;
    wire signed [9:0] impact = fx==5 && age<180 ? (noise[0] ? 22 : -22) : 0;
    wire signed [9:0] effect_sample = fx==0 ? 0 :
        (fx==2 || fx==3) ? (tone >>> 9) : (tone >>> 7)+impact;
    wire [8:0] mix = 128 + music + effect_sample;
    // 8-bit PWM. At 20 MHz the carrier is 78.125 kHz.
`ifdef SYNTHESIS
    reg [7:0] carrier, duty;
    always @(posedge clk) begin
        if(!resetn) begin
            duty<=128;
            carrier<=0;
            audio_out<=0;
        end else begin
            carrier<=carrier+1;
            if(carrier==0) duty<=mix[7:0];
            audio_out<=carrier==0 ? mix!=0 : carrier<duty;
        end
    end
`else
    // Fit a full PWM period into 48 ns of the 50 ns XSim cycle.
    always @(posedge clk) begin
        audio_out=1;
        if(resetn) #(0.1875*mix);
        else #24;
        audio_out=0;
    end
`endif
    always @(posedge clk) begin
        if(!resetn) begin
            divider<=0; last<=0; prefix<=0; playing<=0; step<=0; beat<=0;
            lead<=0; effect<=0; fx<=0; age<=0; noise<=1;

        end else begin

            last<=event_code;
            if(divider==DIV-1) begin
                divider<=0;
                if(playing) begin
                    lead<=lead+pitch;
                    beat<=beat+1;
                    if(beat==895) begin beat<=0; step<=step+1; end
                end
                if(fx!=0) begin
                    effect<=effect+sweep;
                    noise<={noise[13:0],noise[14]^noise[13]};
                    age<=age+1;
                    if(age==duration-1) begin fx<=0; age<=0; end
                end
            end else divider<=divider+1;
            // Commands: 1 eat, 21 play, 22 off, 23 boot, 32 pause, 31 bonus, 33 crash.
            if(event_code!=0 && last==0) begin
                if(prefix==0 && event_code!=1) prefix<=event_code;
                else begin
                    prefix<=0; effect<=0; age<=0;
                    case ({prefix,event_code})
                        4'b0001: fx<=1;
                        4'b1001: begin
                            playing<=1;
                            fx<=0;

                            lead<=0;
                            beat<=0;
                        end
                        4'b1010: begin playing<=0; fx<=3; end
                        4'b1011: begin playing<=0; fx<=2; step<=0; beat<=0; end
                        4'b1101: fx<=4;
                        4'b1110: begin playing<=0; fx<=0; end
                        4'b1111: begin playing<=0; fx<=5; end
                    endcase
                end
            end
        end
    end
endmodule

