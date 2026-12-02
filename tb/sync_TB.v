
`timescale 1ns / 1ps

module sync_TB;

    reg clk;
    reg rst;
    reg [7:0] wdata;
    reg ren, wen;

    wire [7:0] rdata;
    wire full, empty;

    integer errors;
    integer i;

    // DUT
    syncFIFO dut (
        .clk(clk),
        .rst(rst),
        .wdata(wdata),
        .ren(ren),
        .wen(wen),
        .rdata(rdata),
        .full(full),
        .empty(empty)
    );

    // Clock: 10 ns period
    always #5 clk = ~clk;


    // ------------------------------------------------
    // CYCLE-BY-CYCLE DEBUG MONITOR
    // ------------------------------------------------

    reg mon_wr, mon_rd;
    reg [2:0] wp_old, rp_old;
    reg full_old, empty_old;

    always @(posedge clk) begin

        // Capture values immediately BEFORE DUT NBA updates
        mon_wr = (!rst && wen && !full);
        mon_rd = (!rst && ren && !empty);

        wp_old = dut.wp;
        rp_old = dut.rp;
        full_old = full;
        empty_old = empty;

        // Wait for nonblocking assignments to settle
        #1;

        $display(
        "TIME=%0t | rst=%b | wen=%b ren=%b | wdata=%h | WR=%b RD=%b | wp=%0d->%0d rp=%0d->%0d | full=%b->%b empty=%b->%b | rdata=%h",
        $time, rst, wen, ren, wdata,
        mon_wr, mon_rd,
        wp_old, dut.wp,
        rp_old, dut.rp,
        full_old, full,
        empty_old, empty,
        rdata
        );

    end


    // ------------------------------------------------
    // RESET TASK
    // ------------------------------------------------

    task do_reset;
        begin
            @(negedge clk);
            rst = 1;
            wen = 0;
            ren = 0;
            wdata = 0;

            repeat (2) @(negedge clk);

            rst = 0;

            @(negedge clk);

            if (empty !== 1'b1 || full !== 1'b0) begin
                $display("FAIL: RESET | full=%b empty=%b", full, empty);
                errors = errors + 1;
            end
            else
                $display("PASS: RESET");
        end
    endtask


    // ------------------------------------------------
    // WRITE TASK
    // ------------------------------------------------

    task write_word(input [7:0] data);
        begin
            @(negedge clk);

            wdata = data;
            wen = 1;
            ren = 0;

            @(posedge clk);
            #2;

            @(negedge clk);
            wen = 0;
        end
    endtask


    // ------------------------------------------------
    // READ TASK
    // ------------------------------------------------

    task read_word(input [7:0] expected);
        begin
            @(negedge clk);

            ren = 1;
            wen = 0;

            @(posedge clk);
            #2;

            if (rdata !== expected) begin
                $display(
                    "FAIL: READ | expected=%h actual=%h",
                    expected, rdata
                );
                errors = errors + 1;
            end
            else begin
                $display(
                    "PASS: READ | expected=%h actual=%h",
                    expected, rdata
                );
            end

            @(negedge clk);
            ren = 0;
        end
    endtask


    // ------------------------------------------------
    // MAIN TEST SEQUENCE
    // ------------------------------------------------

    initial begin

        clk = 0;
        rst = 1;
        wdata = 0;
        ren = 0;
        wen = 0;
        errors = 0;

        $timeformat(-9, 0, " ns", 8);

        $display("\n========== SYNC FIFO TEST START ==========\n");

        // TEST 1: RESET
        $display("\n========== TEST 1: RESET ==========");

        do_reset();


        // TEST 2: FILL FIFO
        $display("\n========== TEST 2: FILL FIFO ==========");

        for (i = 0; i < 8; i = i + 1)
            write_word(8'hA0 + i);

        #2;

        if (full !== 1'b1 || empty !== 1'b0) begin
            $display("FAIL: FIFO should be FULL | full=%b empty=%b", full, empty);
            errors = errors + 1;
        end
        else
            $display("PASS: FIFO FULL after 8 writes");


        // TEST 3: WRITE WHILE FULL
        $display("\n========== TEST 3: WRITE WHILE FULL ==========");

        write_word(8'hFF);

        if (full !== 1'b1) begin
            $display("FAIL: FULL flag dropped");
            errors = errors + 1;
        end
        else
            $display("PASS: Ninth write rejected");


        // TEST 4: DRAIN FIFO
        $display("\n========== TEST 4: READ ALL 8 WORDS ==========");

        for (i = 0; i < 8; i = i + 1)
            read_word(8'hA0 + i);

        #2;

        if (empty !== 1'b1 || full !== 1'b0) begin
            $display("FAIL: FIFO should be EMPTY | full=%b empty=%b", full, empty);
            errors = errors + 1;
        end
        else
            $display("PASS: FIFO EMPTY after 8 reads");


        // TEST 5: READ WHILE EMPTY
        $display("\n========== TEST 5: READ WHILE EMPTY ==========");

        @(negedge clk);
        ren = 1;

        @(posedge clk);
        #2;

        if (empty !== 1'b1) begin
            $display("FAIL: Empty read incorrectly changed FIFO state");
            errors = errors + 1;
        end
        else
            $display("PASS: Empty read rejected");

        @(negedge clk);
        ren = 0;


        // TEST 6: SIMULTANEOUS READ AND WRITE
        $display("\n========== TEST 6: SIMULTANEOUS READ/WRITE ==========");

        write_word(8'h31);

        @(negedge clk);
        wdata = 8'h42;
        wen = 1;
        ren = 1;

        @(posedge clk);
        #2;

        if (rdata !== 8'h31) begin
            $display("FAIL: Simultaneous read | expected=31 actual=%h", rdata);
            errors = errors + 1;
        end
        else
            $display("PASS: Simultaneous read returned 31");

        @(negedge clk);
        wen = 0;
        ren = 0;

        read_word(8'h42);


        // TEST 7: POINTER WRAPAROUND
        $display("\n========== TEST 7: POINTER WRAPAROUND ==========");

        do_reset();

        for (i = 0; i < 10; i = i + 1) begin

            // Write
            @(negedge clk);
            wdata = i;
            wen = 1;
            ren = 0;

            @(posedge clk);
            #2;

            // Read
            @(negedge clk);
            wen = 0;
            ren = 1;

            @(posedge clk);
            #2;

            if (rdata !== i[7:0]) begin
                $display(
                    "FAIL: WRAPAROUND | i=%0d expected=%h actual=%h",
                    i, i[7:0], rdata
                );
                errors = errors + 1;
            end
            else
                $display("PASS: WRAPAROUND | i=%0d data=%h", i, rdata);

        end

        @(negedge clk);
        wen = 0;
        ren = 0;


        // FINAL RESULT
        $display("\n========================================");

        if (errors == 0)
            $display("       ALL TESTS PASSED");
        else
            $display("       TESTS FAILED: %0d errors", errors);

        $display("========================================\n");

        $finish;

    end

endmodule
