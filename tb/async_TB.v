`timescale 1ns / 1ps

module async_TB;

    reg wclk, rclk;
    reg rst;
    reg ren, wen;
    reg [7:0] wdata;

    wire [7:0] rdata;
    wire full, empty;

    integer errors;
    integer i;

    // Snapshots used by the cycle-by-cycle monitors
    reg w_accept;
    reg [3:0] wbin_before, wgray_before, wq2_before, wbin_next_before, wgray_next_before;
    reg wfull_before, wfull_next_before;

    reg r_accept;
    reg [3:0] rbin_before, rgray_before, rq4_before, rbin_next_before, rgray_next_before;
    reg rempty_before, rempty_next_before;

    reg [3:0] sim_old_wp, sim_old_rp;

    // DUT
    async_fifo dut (
        .wclk(wclk),
        .rclk(rclk),
        .rst(rst),
        .ren(ren),
        .wen(wen),
        .wdata(wdata),
        .rdata(rdata),
        .full(full),
        .empty(empty)
    );

    // Independent clocks: write period = 10 ns, read period = 14 ns
    initial wclk = 1'b0;
    always #5 wclk = ~wclk;

    initial rclk = 1'b0;
    always #7 rclk = ~rclk;

    // Write-domain monitor: snapshot before NBA, print after NBA
    always @(posedge wclk) begin
        w_accept          = dut.do_wr;
        wbin_before       = dut.bwp;
        wgray_before      = dut.gwp;
        wq2_before        = dut.q2;
        wbin_next_before  = dut.wbn;
        wgray_next_before = dut.wgn;
        wfull_before      = full;
        wfull_next_before = dut.fulln;

        #1;
        $display(
            "WCLK @%0t | rst=%b wen=%b wdata=%h accept=%b | BWP=%h->%h GWP=%h->%h | q2=%h | wbin_next=%h wgray_next=%h | FULL=%b->%b fulln(pre)=%b",
            $time, rst, wen, wdata, w_accept,
            wbin_before, dut.bwp,
            wgray_before, dut.gwp,
            wq2_before,
            wbin_next_before, wgray_next_before,
            wfull_before, full, wfull_next_before
        );
    end

    // Read-domain monitor
    always @(posedge rclk) begin
        r_accept           = dut.do_rd;
        rbin_before        = dut.brp;
        rgray_before       = dut.grp;
        rq4_before         = dut.q4;
        rbin_next_before   = dut.rbn;
        rgray_next_before  = dut.rgn;
        rempty_before      = empty;
        rempty_next_before = dut.emptyn;

        #1;
        $display(
            "RCLK @%0t | rst=%b ren=%b accept=%b | RDATA=%h | BRP=%h->%h GRP=%h->%h | q4=%h | rbin_next=%h rgray_next=%h | EMPTY=%b->%b emptyn(pre)=%b",
            $time, rst, ren, r_accept, rdata,
            rbin_before, dut.brp,
            rgray_before, dut.grp,
            rq4_before,
            rbin_next_before, rgray_next_before,
            rempty_before, empty, rempty_next_before
        );
    end

    // Reset is held across multiple edges of both clocks
    task reset_fifo;
        begin
            @(negedge wclk);
            rst   = 1'b1;
            wen   = 1'b0;
            ren   = 1'b0;
            wdata = 8'h00;

            repeat (4) @(posedge wclk);
            repeat (4) @(posedge rclk);

            @(negedge wclk);
            #1 rst = 1'b0;

            repeat (2) @(posedge wclk);
            repeat (2) @(posedge rclk);
            #2;

            if (full !== 1'b0 || empty !== 1'b1) begin
                $display("FAIL: RESET | full=%b empty=%b", full, empty);
                errors = errors + 1;
            end
            else begin
                $display("PASS: RESET | full=0 empty=1");
            end
        end
    endtask

    // Wait for synchronized flags
    task wait_not_empty;
        integer timeout;
        begin
            timeout = 0;
            while ((empty !== 1'b0) && (timeout < 20)) begin
                @(posedge rclk);
                #2;
                timeout = timeout + 1;
            end
            if (empty !== 1'b0) begin
                $display("FAIL: TIMEOUT waiting for empty=0");
                errors = errors + 1;
            end
        end
    endtask

    task wait_empty;
        integer timeout;
        begin
            timeout = 0;
            while ((empty !== 1'b1) && (timeout < 20)) begin
                @(posedge rclk);
                #2;
                timeout = timeout + 1;
            end
            if (empty !== 1'b1) begin
                $display("FAIL: TIMEOUT waiting for empty=1");
                errors = errors + 1;
            end
        end
    endtask

    task wait_not_full;
        integer timeout;
        begin
            timeout = 0;
            while ((full !== 1'b0) && (timeout < 20)) begin
                @(posedge wclk);
                #2;
                timeout = timeout + 1;
            end
            if (full !== 1'b0) begin
                $display("FAIL: TIMEOUT waiting for full=0");
                errors = errors + 1;
            end
        end
    endtask

    // Write one word and check pointer advancement
    task write_word;
        input [7:0] data_in;
        reg [3:0] old_wp;
        begin
            @(negedge wclk);
            wen   = 1'b1;
            ren   = 1'b0;
            wdata = data_in;

            old_wp = dut.bwp;

            @(posedge wclk);
            #2;

            if (dut.bwp !== (old_wp + 4'd1)) begin
                $display(
                    "FAIL: WRITE %h | expected BWP=%h got=%h full=%b",
                    data_in, old_wp + 4'd1, dut.bwp, full
                );
                errors = errors + 1;
            end
            else begin
                $display(
                    "PASS: WRITE accepted | data=%h BWP=%h",
                    data_in, dut.bwp
                );
            end

            @(negedge wclk);
            wen = 1'b0;
        end
    endtask

    // Read one word and check data and pointer advancement
    task read_word;
        input [7:0] expected;
        reg [3:0] old_rp;
        begin
            wait_not_empty;

            @(negedge rclk);
            ren = 1'b1;
            wen = 1'b0;

            old_rp = dut.brp;

            @(posedge rclk);
            #2;

            if (dut.brp !== (old_rp + 4'd1)) begin
                $display(
                    "FAIL: READ pointer | expected BRP=%h got=%h",
                    old_rp + 4'd1, dut.brp
                );
                errors = errors + 1;
            end

            if (rdata !== expected) begin
                $display(
                    "FAIL: READ data | expected=%h got=%h",
                    expected, rdata
                );
                errors = errors + 1;
            end
            else begin
                $display(
                    "PASS: READ | expected=%h actual=%h BRP=%h",
                    expected, rdata, dut.brp
                );
            end

            @(negedge rclk);
            ren = 1'b0;
        end
    endtask

    // Main test sequence
    initial begin
        rst   = 1'b1;
        wen   = 1'b0;
        ren   = 1'b0;
        wdata = 8'h00;
        errors = 0;

        $timeformat(-9, 0, " ns", 8);

        $display("");
        $display("======================================================");
        $display("              ASYNC FIFO TEST START");
        $display("       WCLK period = 10 ns, RCLK period = 14 ns");
        $display("======================================================");

        // TEST 1: reset
        $display("");
        $display("--------------- TEST 1: RESET ----------------");
        reset_fifo;

        // TEST 2: fill all eight locations
        $display("");
        $display("--------------- TEST 2: FILL FIFO ----------------");

        for (i = 0; i < 8; i = i + 1)
            write_word(8'hA0 + i);

        wait_not_empty;

        if (full !== 1'b1) begin
            $display("FAIL: FIFO should be FULL after 8 writes | full=%b", full);
            errors = errors + 1;
        end
        else begin
            $display("PASS: FIFO FULL after 8 writes");
        end

        if (empty !== 1'b0) begin
            $display("FAIL: FIFO should not be EMPTY after writes");
            errors = errors + 1;
        end
        else begin
            $display("PASS: EMPTY deasserted after write-pointer synchronization");
        end

        // TEST 3: ninth write must be rejected
        $display("");
        $display("--------------- TEST 3: WRITE WHILE FULL ----------------");

        @(negedge wclk);
        wen = 1'b1;
        ren = 1'b0;
        wdata = 8'hFF;
        sim_old_wp = dut.bwp;

        @(posedge wclk);
        #2;

        if (dut.bwp !== sim_old_wp) begin
            $display("FAIL: Ninth write was not rejected | BWP=%h", dut.bwp);
            errors = errors + 1;
        end
        else if (full !== 1'b1) begin
            $display("FAIL: FULL dropped during rejected write");
            errors = errors + 1;
        end
        else begin
            $display("PASS: Ninth write rejected; BWP remains %h", dut.bwp);
        end

        @(negedge wclk);
        wen = 1'b0;

        // TEST 4: read all eight words in FIFO order
        $display("");
        $display("--------------- TEST 4: READ ALL 8 WORDS ----------------");

        for (i = 0; i < 8; i = i + 1)
            read_word(8'hA0 + i);

        wait_empty;

        if (empty !== 1'b1) begin
            $display("FAIL: FIFO should be EMPTY after 8 reads");
            errors = errors + 1;
        end
        else begin
            $display("PASS: FIFO EMPTY after 8 reads");
        end

        // Read pointer must cross q1/q2 before FULL clears.
        wait_not_full;
        $display("PASS: FULL deasserted after read-pointer synchronization");

        // TEST 5: read while empty must be rejected
        $display("");
        $display("--------------- TEST 5: READ WHILE EMPTY ----------------");

        @(negedge rclk);
        ren = 1'b1;
        wen = 1'b0;
        sim_old_rp = dut.brp;

        @(posedge rclk);
        #2;

        if (dut.brp !== sim_old_rp) begin
            $display("FAIL: Empty read incorrectly advanced BRP");
            errors = errors + 1;
        end
        else if (empty !== 1'b1) begin
            $display("FAIL: EMPTY dropped without a write");
            errors = errors + 1;
        end
        else begin
            $display("PASS: Read while empty rejected");
        end

        @(negedge rclk);
        ren = 1'b0;

        // TEST 6: simultaneous read and write, with one item present
        $display("");
        $display("--------------- TEST 6: SIMULTANEOUS READ/WRITE ----------------");

        write_word(8'h31);
        wait_not_empty;

        @(negedge wclk);
        wen = 1'b1;
        ren = 1'b1;
        wdata = 8'h42;

        sim_old_wp = dut.bwp;
        sim_old_rp = dut.brp;

        fork
            begin
                @(posedge wclk);
                #2;
                if (dut.bwp !== (sim_old_wp + 4'd1)) begin
                    $display("FAIL: Simultaneous write pointer did not advance");
                    errors = errors + 1;
                end
                else begin
                    $display("PASS: Simultaneous write accepted | data=42");
                end

                @(negedge wclk);
                wen = 1'b0;
            end

            begin
                @(posedge rclk);
                #2;
                if (dut.brp !== (sim_old_rp + 4'd1)) begin
                    $display("FAIL: Simultaneous read pointer did not advance");
                    errors = errors + 1;
                end

                if (rdata !== 8'h31) begin
                    $display(
                        "FAIL: Simultaneous read | expected=31 got=%h",
                        rdata
                    );
                    errors = errors + 1;
                end
                else begin
                    $display("PASS: Simultaneous read returned 31");
                end

                @(negedge rclk);
                ren = 1'b0;
            end
        join

        read_word(8'h42);
        wait_empty;

        // TEST 7: pointer wraparound
        $display("");
        $display("--------------- TEST 7: POINTER WRAPAROUND ----------------");

        reset_fifo;

        for (i = 0; i < 10; i = i + 1) begin
            write_word(8'hC0 + i);
            read_word(8'hC0 + i);
            wait_empty;
        end

        $display("PASS: Completed 10 write/read pairs across pointer wraparound");

        // Final result
        $display("");
        $display("======================================================");

        if (errors == 0)
            $display("              ALL TESTS PASSED");
        else
            $display("          TESTBENCH FAILED: %0d ERROR(S)", errors);

        $display("======================================================");
        $display("");

        $finish;
    end

endmodule
