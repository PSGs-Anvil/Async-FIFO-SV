`timescale 1ns/1ps
module async_fifo_8x8(
    input wr_clk, rd_clk, rst, wr_en, rd_en,
    input [7:0] data_in,
    output reg [7:0] data_out,
    output reg full, empty
);
    reg [7:0] mem [0:7];
    reg [3:0] wr_bin, rd_bin, wr_gray, rd_gray;
    (* ASYNC_REG = "TRUE" *) reg [3:0] wr_gray_sync1, wr_gray_sync2;
    (* ASYNC_REG = "TRUE" *) reg [3:0] rd_gray_sync1, rd_gray_sync2;

    // Assert reset together and release it locally in each domain.
    (* ASYNC_REG = "TRUE" *) reg [1:0] wr_rst_sync, rd_rst_sync;
    always @(posedge wr_clk or posedge rst)
        if (rst) wr_rst_sync <= 2'b11;
        else wr_rst_sync <= {wr_rst_sync[0], 1'b0};

    always @(posedge rd_clk or posedge rst)
        if (rst) rd_rst_sync <= 2'b11;
        else rd_rst_sync <= {rd_rst_sync[0], 1'b0};

    wire wr_rst = wr_rst_sync[1];
    wire rd_rst = rd_rst_sync[1];
    wire wr_fire = wr_en && !full && !wr_rst;
    wire rd_fire = rd_en && !empty && !rd_rst;
    wire [3:0] wr_bin_next = wr_bin + wr_fire;
    wire [3:0] rd_bin_next = rd_bin + rd_fire;
    wire [3:0] wr_gray_next = wr_bin_next ^ (wr_bin_next >> 1);
    wire [3:0] rd_gray_next = rd_bin_next ^ (rd_bin_next >> 1);

    // Write domain samples the registered Gray read pointer.
    always @(posedge wr_clk or posedge wr_rst) begin
        if (wr_rst) begin
            wr_bin <= 0;
            wr_gray <= 0;
            rd_gray_sync1 <= 0;
            rd_gray_sync2 <= 0;
            full <= 0;
        end else begin
            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;
            wr_bin <= wr_bin_next;
            wr_gray <= wr_gray_next;
            // A distance of eight in binary flips the top two Gray bits.
            full <= (wr_gray_next == {~rd_gray_sync2[3:2], rd_gray_sync2[1:0]});
        end
    end

    // Read domain samples the registered Gray write pointer.
    always @(posedge rd_clk or posedge rd_rst) begin
        if (rd_rst) begin
            rd_bin <= 0;
            rd_gray <= 0;
            wr_gray_sync1 <= 0;
            wr_gray_sync2 <= 0;
            empty <= 1;
        end else begin
            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;
            rd_bin <= rd_bin_next;
            rd_gray <= rd_gray_next;
            empty <= (rd_gray_next == wr_gray_sync2);
        end
    end

    always @(posedge wr_clk)
        if (wr_fire) mem[wr_bin[2:0]] <= data_in;

    always @(posedge rd_clk)
        if (rd_rst) data_out <= 0;
        else if (rd_fire) data_out <= mem[rd_bin[2:0]];
endmodule
