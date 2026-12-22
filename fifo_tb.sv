`timescale 1ns/1ps
module fifo_tb;
    bit wr_clk, rd_clk, rst, wr_en, rd_en;
    logic [7:0] data_in, data_out;
    wire full, empty;
    async_fifo_8x8 dut(.*);

    int wh, rh, seed, random_state;
    int writes, reads, blocked_w, blocked_r, flushed, overlaps;
    logic [7:0] expected[$], last_out;
    logic [3:0] old_w, old_r;
    bit take_w, take_r;

    initial begin
        if (!$value$plusargs("WH=%d", wh)) wh = 5;
        if (!$value$plusargs("RH=%d", rh)) rh = 7;
        if (!$value$plusargs("SEED=%d", seed)) seed = 23;
        if (wh < 1 || rh < 1) $fatal(1,"Invalid half period");

        fork
            forever #(wh) wr_clk = !wr_clk;
            forever #(rh) rd_clk = !rd_clk;
        join
    end

    always @(posedge wr_clk) begin
        old_w = dut.wr_gray;
        take_w = wr_en && !full && !dut.wr_rst;
        if (wr_en && full) blocked_w++;
        if (take_w) begin
            if (expected.size() >= 8) $fatal(1,"Overflow");
            expected.push_back(data_in);
            writes++;
        end
        #1ps;
        if (!dut.wr_rst) begin
            if (take_w ? !$onehot(old_w ^ dut.wr_gray) : old_w !== dut.wr_gray)
                $fatal(1,"Write pointer at %t",$time);
            if (expected.size()==8 && full !== 1) $fatal(1,"Missing full");
        end
    end

    always @(posedge rd_clk) begin
        old_r = dut.rd_gray;
        take_r = rd_en && !empty && !dut.rd_rst;
        if (rd_en && empty) blocked_r++;
        if (dut.rd_rst) last_out = 0;
        if (take_r) begin
            if (expected.size() == 0) $fatal(1,"Underflow");
            last_out = expected.pop_front();
            reads++;
            if (wr_en) overlaps++;
        end
        #1ps;
        if (data_out !== last_out)
            $fatal(1,"Read %0d expected %h got %h",reads,last_out,data_out);
        if (!dut.rd_rst) begin
            if (take_r ? !$onehot(old_r ^ dut.rd_gray) : old_r !== dut.rd_gray)
                $fatal(1,"Read pointer at %t",$time);
            if (expected.size() == 0 && empty !== 1) $fatal(1,"Missing empty");
        end
    end

    task automatic reset_fifo;
        #0.25;
        rst = 1;
        flushed += expected.size();
        expected.delete();
        repeat (3) @(posedge rd_clk);
        repeat (3) @(posedge wr_clk);
        #0.25;
        if (full !== 0 || empty !== 1 || data_out !== 0) $fatal(1,"Reset");
        rst = 0;
        repeat (3) @(posedge wr_clk);
        repeat (3) @(posedge rd_clk);
    endtask

    task automatic push(input int count);
        repeat (count) begin
            @(negedge wr_clk);
            wr_en = 1;
            data_in = 8'($urandom);
        end
        @(negedge wr_clk);
        wr_en = 0;
    endtask

    task automatic drain;
        @(negedge rd_clk);
        rd_en = 1;
        while (expected.size() != 0) @(negedge rd_clk);
        repeat (4) @(negedge rd_clk);
        rd_en = 0;
        repeat (4) @(negedge wr_clk);
        if (empty !== 1 || full !== 0) $fatal(1,"Flags after drain");
    endtask

    initial begin
        #1ps;
        random_state = $urandom(seed);
        reset_fifo();
        push(9);
        if (writes != 8 || blocked_w != 1) $fatal(1,"Capacity");
        drain();
        push(5);
        reset_fifo();
        fork
            begin
                repeat (1200) begin
                    @(negedge wr_clk);
                    wr_en = $urandom_range(99) < 75;
                    data_in = 8'($urandom);
                end
                @(negedge wr_clk);
                wr_en = 0;
            end
            begin
                repeat (1200) begin
                    @(negedge rd_clk);
                    rd_en = $urandom_range(99) < 70;
                end
                @(negedge rd_clk);
                rd_en = 0;
            end
        join
        drain();
        if (writes != reads + flushed || flushed != 5 || blocked_r == 0 ||
            reads < 32 || overlaps == 0) $fatal(1,"Incomplete run");
        $display("PASS clocks=%0d/%0d writes=%0d reads=%0d flushed=%0d rejected=%0d/%0d overlap=%0d",
                 2*wh,2*rh,writes,reads,flushed,blocked_w,blocked_r,overlaps);
        $finish;
    end
    initial #1000000 $fatal(1,"Timeout");
endmodule

