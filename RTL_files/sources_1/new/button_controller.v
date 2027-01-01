`timescale 1ns/1ps
module snake_buttons #(
    parameter integer FILTER_CYCLES = 100000
)(
    input clk, resetn, ack,
    input [5:0] buttons,
    output [2:0] keys,
    output [31:0] gpio
);
    // Synchronize active-high button pins.
    (* ASYNC_REG="TRUE" *) reg [5:0] meta, sync;
    reg [5:0] stable, pressed;
    localparam WIDTH = $clog2(FILTER_CYCLES+1);
    reg [WIDTH-1:0] age [0:5];
    integer i;
    always @(posedge clk) begin
        if (!resetn) begin
            meta <= 0;
            sync <= 0;
            stable <= 0;
            pressed <= 0;
            for (i=0; i<6; i=i+1) age[i] <= 0;
        end else begin
            meta <= buttons;
            sync <= meta;
            pressed <= 0;
            for (i=0; i<6; i=i+1) begin
                if (sync[i] == stable[i]) age[i] <= 0;
                else if (age[i] == FILTER_CYCLES-1) begin
                    stable[i] <= sync[i];
                    pressed[i] <= sync[i];
                    age[i] <= 0;
                end else age[i] <= age[i]+1'b1;
            end
        end
    end

    // Serialize simultaneous presses in pin order.
    reg [5:0] pending;
    wire [5:0] events = pending | pressed;
    wire [2:0] key = events[0] ? 1 : events[1] ? 2 :
                     events[2] ? 3 : events[3] ? 4 :
                     events[4] ? 5 : events[5] ? 6 : 0;
    reg [2:0] fifo [0:3];
    reg [1:0] wr, rd;
    reg [2:0] count;
    reg seen;
    wire empty = count==0;
    wire full = count==4;
    wire pop = (seen!=ack) && !empty;
    wire push = |events;
    wire accept = push && (!full || pop);
    always @(posedge clk) begin
        if (!resetn) begin
            pending <= 0;
            wr <= 0;
            rd <= 0;
            count <= 0;
            seen <= 0;

        end else begin
            pending <= events & (events-1'b1);
            seen <= ack;

            if (accept) begin
                fifo[wr] <= key;
                wr <= wr+1'b1;
            end
            if (pop) rd <= rd+1'b1;
            case ({accept,pop})
                2'b10: count <= count+1'b1;
                2'b01: count <= count-1'b1;
                default: count <= count;
            endcase
        end
    end
    // Zero means no pending command.
    assign keys = empty ? 3'b0 : fifo[rd];
    assign gpio = {28'b0,stable[4],keys};
endmodule



