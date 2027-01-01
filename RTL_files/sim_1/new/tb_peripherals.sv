`timescale 1ns/1ps
module tb_peripherals;
 bit clk,resetn,ack;
 bit [5:0] buttons;
 wire [2:0] keys;
 wire [31:0] gpio;

 bit [1:0] event_code;
 wire audio_out;
 always #25 clk=~clk;
 snake_buttons #(.FILTER_CYCLES(16)) b(.*);
 audio_controller #(.CLOCK_HZ(20000)) a(.*);
 task automatic pulse_code(input logic [1:0] code);
   event_code=code;
   repeat(4) @(negedge clk);
   event_code=0;
   repeat(4) @(negedge clk);
 endtask
 task automatic check_pin(input bit active);
   integer ones;
   realtime pulse_start;
   bit audible;
   audible=0;
   repeat(128) begin
     @(posedge clk);
     pulse_start=$realtime;
     // Recover the duty cycle from the external speaker pin.
     @(negedge audio_out);
     ones=$rtoi(($realtime-pulse_start)/0.1875+0.5);
     if(ones!=128) audible=1;
   end
   if(active && !audible) $fatal(1,"Silent channel");
   if(!active && audible) $fatal(1,"Expected silence");
 endtask
 initial begin
   repeat(4) @(negedge clk);
   resetn=1;
   repeat(4)begin
     buttons=1;
     repeat(4) @(negedge clk);
     buttons=0;
     repeat(4) @(negedge clk);
   end
   if(keys!==0)$fatal(1,"Bounce");
   buttons=1;
   repeat(40) @(negedge clk);
   if(keys!=1)$fatal(1,"Up");
   ack=1;
   repeat(40) @(negedge clk);
   if(keys!=0)$fatal(1,"Held key repeated");
   buttons=0;
   repeat(40) @(negedge clk);
   buttons=3;
   repeat(40) @(negedge clk);
   if(keys!=1)$fatal(1,"First");
   ack=0;
   repeat(3) @(negedge clk);
   if(keys!=2)$fatal(1,"Second");
   buttons=16;
   repeat(40) @(negedge clk);
   if(!gpio[3]) $fatal(1,"Esc level");
   check_pin(0);
   pulse_code(2); pulse_code(3); check_pin(1);
   repeat(4100) @(negedge clk);
   check_pin(0);
   pulse_code(2); pulse_code(1); check_pin(1);
   pulse_code(1); check_pin(1);
   if(!a.playing || a.fx!=1) $fatal(1,"Mix");
   pulse_code(3); pulse_code(2); check_pin(0);
   pulse_code(2); pulse_code(2); check_pin(1);
   repeat(4100) @(negedge clk);
   check_pin(0);
   $display("PASS BUTTON AUDIO");
   $finish;
 end
endmodule

