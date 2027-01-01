`timescale 1ns/1ps
// Latch each new display word.
module display_interface(input clk,resetn,input [28:0] command,
 output reg [27:0] word_out,output reg strobe);
 reg seen;
 always @(posedge clk) begin
   if (!resetn) begin seen<=0; word_out<=0; strobe<=0; end
   else begin
     // Detect either transition on bit 28.
     strobe<=command[28]!=seen;
     seen<=command[28];
     // Hold the last word between transfers.
     if (command[28]!=seen) word_out<=command[27:0];
   end
 end
endmodule

