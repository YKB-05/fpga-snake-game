//Copyright 1986-2022 Xilinx, Inc. All Rights Reserved.
//Copyright 2022-2025 Advanced Micro Devices, Inc. All Rights Reserved.
//--------------------------------------------------------------------------------
//Tool Version: Vivado v.2025.2 (win64) Build 6299465 Fri Nov 14 19:35:11 GMT 2025
//Date        : Wed Dec 30 23:10:12 2026
//Host        : YKB running 64-bit major release  (build 9200)
//Command     : generate_target snake_system_wrapper.bd
//Design      : snake_system_wrapper
//Purpose     : IP block netlist
//--------------------------------------------------------------------------------
`timescale 1 ps / 1 ps

module snake_system_wrapper
   (audio_out,
    buttons,
    clk_100MHz,
    keys,
    reset_i,
    sound_code,
    strobe,
    word_out);
  output audio_out;
  input [5:0]buttons;
  input clk_100MHz;
  output [2:0]keys;
  input reset_i;
  output [1:0]sound_code;
  output strobe;
  output [27:0]word_out;

  wire audio_out;
  wire [5:0]buttons;
  wire clk_100MHz;
  wire [2:0]keys;
  wire reset_i;
  wire [1:0]sound_code;
  wire strobe;
  wire [27:0]word_out;

  snake_system snake_system_i
       (.audio_out(audio_out),
        .buttons(buttons),
        .clk_100MHz(clk_100MHz),
        .keys(keys),
        .reset_i(reset_i),
        .sound_code(sound_code),
        .strobe(strobe),
        .word_out(word_out));
endmodule
