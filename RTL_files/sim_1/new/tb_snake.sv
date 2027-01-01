`timescale 1ns/1ps
module tb_snake;
 import "DPI-C" function int snake_poll();
 import "DPI-C" function void snake_frame(input int meta,input int row,input int mask);
 import "DPI-C" function void snake_close();
 import "DPI-C" function int snake_window_check(input int stage);
 bit clk_100MHz, test_mode, window_test;
 bit reset_i=1;
 wire clk=dut.snake_system_i.uBee.clk_i;
 wire resetn=dut.snake_system_i.uBee.rst_ni;
 import "DPI-C" function int snake_sound(input int code);
 bit [5:0] buttons;
 wire audio_out;
 wire [1:0] sound_code;
 bit [3:0] heard;
 // Capture the physical audio pin only.
 integer audio_status;
 always @(posedge clk) if(resetn) begin : audio_capture
   integer ones;
   realtime pulse_start;
   if(test_mode) heard[sound_code]=1;
   else begin
     pulse_start=$realtime;
     // Recover the duty cycle from the external speaker pin.
     @(negedge audio_out);
     ones=$rtoi(($realtime-pulse_start)/0.1875+0.5);
     audio_status=snake_sound(ones);
   end
 end
 wire [2:0] keys;
 wire [27:0] word_out;
 wire strobe;
 snake_system_wrapper dut(.*);
 always #5 clk_100MHz=~clk_100MHz;
 initial begin
   #100000;
   if(resetn!==1) $fatal(1,"Clock/reset startup timeout");
 end
 integer scale;
 initial begin
   if (!$value$plusargs("SCALE:%d",scale)) scale=1800;
   if (scale<1 || scale>5000) $fatal(1,"Invalid SCALE");
   #1 dut.snake_system_i.uBee.inst.u_dmem.u_bram.memory_q[0]=scale;
 end
 integer ev;
 integer frames=0;
 integer bonus_pos=-1, reward=0, length_now=0;
 bit bonus_test;

 logic [27:0] header;
 logic [15:0] rows [0:15];
 logic [7:0] head,food,score;
 logic [2:0] state_id;
 integer expected_row=16;
 initial begin
   bonus_test=$test$plusargs("BONUS"); 
   test_mode=$test$plusargs("SELFTEST");
   window_test=$test$plusargs("WINDOW_TEST");
   repeat(100) @(negedge clk_100MHz);
   reset_i=0;
 end
 // One finger press with contact bounce.
 task automatic tap(input integer id);
   repeat (3) begin
     buttons[id-1]=1;
     repeat(3) @(negedge clk);
     buttons[id-1]=0;
     repeat(2) @(negedge clk);
   end
   buttons[id-1]=1;
   repeat(48) @(negedge clk);
   buttons[id-1]=0;
   repeat(48) @(negedge clk);
 endtask
 always @(posedge clk) if (resetn && strobe) begin
   if (word_out[27]) begin
     if(expected_row!=16 && expected_row!=32) $fatal(1,"Incomplete frame");
     bonus_pos=-1;
     reward=0;
     length_now=0;
     header=word_out;
     expected_row=0;
   end else begin
     if(header[26:24]>=5) begin
       if(word_out[20:16]!==expected_row[4:0]) $fatal(1,"Logo order");
       if(!test_mode) snake_frame({4'b0,header},expected_row,{4'b0,word_out});
       expected_row++;
       if(expected_row==32) begin
         state_id=header[26:24];
         frames++;
       end
     end else begin
     if (word_out[19:16]!==expected_row[3:0]) $fatal(1,"Row out of order");
     rows[expected_row]=word_out[15:0];
     length_now += $countones(word_out[15:0]);
     if(word_out[26]) begin
       if(bonus_pos!=-1 || word_out[21:20]==0 || word_out[word_out[25:22]]) $fatal(1,"Invalid bonus");
       bonus_pos={word_out[19:16],word_out[25:22]};
       reward=word_out[21:20];
       if(bonus_pos==header[7:0]) $fatal(1,"Food overlap");
     end
     if(!test_mode) snake_frame({4'b0,header},expected_row,{4'b0,word_out});
     expected_row++;
     if(expected_row==16) begin
       head=header[15:8]; food=header[7:0]; state_id=header[26:24]; score=header[23:16];
       frames++;
       // Check the actual timer against the speed curve.
       if (test_mode && state_id<=2) begin
         if (dut.snake_system_i.uBee.inst.g_timer.u_timer.cmp0_q !==
             ($rtoi(4000000.0/(1.0+0.25*$ln(1.0+score/5.0)/$ln(2.0))) / scale))
           $fatal(1,"Timer mismatch at score %0d",score);
       end
       if (test_mode) $display("frame=%0d state=%0d head=%h score=%0d t=%0t",frames,state_id,head,score,$time);
       if(rows[head[7:4]][head[3:0]]!==1'b1) $fatal(1,"Missing head");
     end
     end
   end
 end
 initial begin
   wait(resetn===1'b1);
   if(!test_mode) forever begin
     ev=snake_poll();
     if(ev==99) begin snake_close(); $finish; end
     if(ev>0 && ev<=6) buttons[ev-1]=1;
     if(ev<0 && ev>=-6) buttons[-ev-1]=0;
     repeat(32) @(negedge clk);
   end
   else begin
     wait(frames==1);
     if(state_id!=5) $fatal(1,"Boot");
     tap(1);
     wait(state_id==1);
     if(head!='h87 || rows[8]!='he0) $fatal(1,"Start");
     wait(score==1);
     if(head!='h8a || rows[8]!='h780) $fatal(1,"Growth");
     if(bonus_test) begin
       tap(2);
       wait(head=='hca);
       tap(3);
       wait(score==2);
       wait(head=='hc0);
       tap(1);
       wait(score==3);
       if(bonus_pos!='h80 || reward!=3) $fatal(1,"Spawn %h",bonus_pos);
       if($test$plusargs("EXPIRE")) begin
         tap(4);
         wait(head=='hb5);
         tap(1);
         wait(head=='h45);
         if(score!=3 || reward!=0) $fatal(1,"Expiry");
       end else begin
         if($test$plusargs("DETOUR") || $test$plusargs("SLOW")) begin
           tap(4);
           if($test$plusargs("SLOW")) wait(head=='hb3);
           else wait(head=='hb2);
           tap(1);
           wait(head=='h82 || head=='h83);
           tap(3);
         end
         wait(head=='h80);
         if(score!=($test$plusargs("SLOW")?4:$test$plusargs("DETOUR")?5:6) || length_now!=7 || reward!=0) $fatal(1,"Reward");
         if(head=='h80 && score<6) tap(1);
         wait(head=='h60);
         if(length_now!=score+3) $fatal(1,"Growth debt");
       end
       $display("PASS BONUS score=%d length=%d",score,length_now);
       $finish;
     end
     tap(1);
     wait(head=='h7a);
     tap(5);
     wait(state_id==2);
     repeat(4500) @(negedge clk);
     if(head!='h7a || state_id!=2) $fatal(1,"Pause");
     tap(5);
     wait(state_id==3);
     if(head!='h0a) $fatal(1,"Wall");
     tap(6);
     wait(state_id==1);
     if(score!=0 || head!='h87) $fatal(1,"Restart");
     if(heard[3:1]!==3'b111) $fatal(1,"Missing tone");
     buttons[4]=1;
     wait(state_id==2);
     for(int phase=8;phase>=1;phase--) begin
       wait(state_id==6 && header[7:0]==phase && expected_row==32);
       @(negedge clk);
     end
     wait(state_id==5);
     $display("PASS reverse transition");
     repeat(17000) @(negedge clk);
     if(state_id!=5) $fatal(1,"Esc carried into menu");
     buttons[4]=0;
     repeat(150) @(negedge clk);
     tap(5);
     repeat(200) @(negedge clk);
     if(state_id!=5) $fatal(1,"Short Esc");
     buttons[4]=1;
     wait(state_id==7 && header[7:0]==18);
     wait(state_id==7 && header[7:0]==0);
     $display("PASS power cycle");
     $display("PASS SNAKE: boot, buttons, growth, turn, pause, resume, wall, restart");
     $finish;
   end
 end
 initial begin
   wait(window_test);
   wait(frames==1);
   if(!snake_window_check(0)) $fatal(1,"No window");
   wait(state_id==1);
   wait(score==1);
   if(!snake_window_check(1)) $fatal(1,"Window frame mismatch");
   wait(state_id==2);
   if(!snake_window_check(2)) $fatal(1,"Window pause mismatch");
   $display("PASS WINDOW: XSim DPI window, up key, growth, escape");
 end
 initial begin
   wait(window_test);
   repeat(120000) @(posedge clk);
   $fatal(1,"Window timeout");
 end
 initial begin
   wait(test_mode);
   repeat(180000) @(posedge clk);
   $fatal(1,"Timed out frames=%0d keys=%h",frames,keys);
 end
endmodule













