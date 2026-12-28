`timescale 1ns/1ps

module tb_present_axi;
    reg S_AXI_ACLK = 0, S_AXI_ARESETN = 0;
    always #5 S_AXI_ACLK = ~S_AXI_ACLK;

    reg [4:0] S_AXI_AWADDR = 0, S_AXI_ARADDR = 0;
    wire [2:0] S_AXI_AWPROT = 0, S_AXI_ARPROT = 0;
    reg S_AXI_AWVALID = 0, S_AXI_WVALID = 0, S_AXI_ARVALID = 0;
    reg S_AXI_BREADY = 0, S_AXI_RREADY = 0;
    reg [31:0] S_AXI_WDATA = 0;
    reg [3:0] S_AXI_WSTRB = 0;
    wire S_AXI_AWREADY, S_AXI_WREADY, S_AXI_ARREADY;
    wire S_AXI_BVALID, S_AXI_RVALID;
    wire [1:0] S_AXI_BRESP, S_AXI_RRESP;
    wire [31:0] S_AXI_RDATA;

    present_rnd_ip_v1_0_S_AXI dut (.*);

    task automatic send_aw(input [4:0] address, input integer delay_cycles);
        repeat (delay_cycles) @(negedge S_AXI_ACLK);
        @(negedge S_AXI_ACLK);
        S_AXI_AWADDR = address;
        S_AXI_AWVALID = 1;
        do @(posedge S_AXI_ACLK); while (!S_AXI_AWREADY);
        @(negedge S_AXI_ACLK);
        S_AXI_AWVALID = 0;
    endtask

    task automatic send_w(input [31:0] data, input [3:0] strobe,
                          input integer delay_cycles);
        repeat (delay_cycles) @(negedge S_AXI_ACLK);
        @(negedge S_AXI_ACLK);
        S_AXI_WDATA = data;
        S_AXI_WSTRB = strobe;
        S_AXI_WVALID = 1;
        do @(posedge S_AXI_ACLK); while (!S_AXI_WREADY);
        @(negedge S_AXI_ACLK);
        S_AXI_WVALID = 0;
    endtask

    task automatic write_check(input [4:0] address, input [31:0] data,
                               input [3:0] strobe, input [1:0] response,
                               input integer aw_delay, w_delay);
        fork
            send_aw(address, aw_delay);
            send_w(data, strobe, w_delay);
        join

        wait (S_AXI_BVALID);
        repeat (3) begin
            @(negedge S_AXI_ACLK);
            if (S_AXI_BVALID !== 1'b1 || S_AXI_BRESP !== response)
                $fatal(1, "Write response mismatch at offset %h", address);
        end
        S_AXI_BREADY = 1;
        @(negedge S_AXI_ACLK);
        S_AXI_BREADY = 0;
    endtask

    task automatic read_check(input [4:0] address, input [31:0] expected,
                              input [1:0] response);
        @(negedge S_AXI_ACLK);
        S_AXI_ARADDR = address;
        S_AXI_ARVALID = 1;
        do @(posedge S_AXI_ACLK); while (!S_AXI_ARREADY);
        @(negedge S_AXI_ACLK);
        S_AXI_ARVALID = 0;

        wait (S_AXI_RVALID);
        repeat (3) begin
            @(negedge S_AXI_ACLK);
            if (S_AXI_RVALID !== 1'b1 || S_AXI_RRESP !== response
                || S_AXI_RDATA !== expected)
                $fatal(1, "Read offset %h: got %h resp %b expected %h resp %b",
                       address, S_AXI_RDATA, S_AXI_RRESP, expected, response);
        end
        S_AXI_RREADY = 1;
        @(negedge S_AXI_ACLK);
        S_AXI_RREADY = 0;
    endtask

    always @(posedge S_AXI_ACLK) begin
        if (S_AXI_ARESETN && dut.start) begin
            #1;
            if ({dut.busy, dut.done} !== 2'b10)
                $fatal(1, "START must clear DONE and set BUSY");

            @(posedge S_AXI_ACLK);
            #1;
            if ({dut.busy, dut.done} !== 2'b01)
                $fatal(1, "Result and DONE must be ready one clock after START");
        end
    end

    initial begin
        #20000;
        $fatal(1, "AXI test timed out");
    end

    initial begin
        repeat (4) @(negedge S_AXI_ACLK);
        S_AXI_ARESETN = 1;

        read_check(5'h14, 0, 0);
        write_check(5'h10, 1, 4'hE, 0, 0, 0);
        read_check(5'h14, 0, 0);

        write_check(5'h00, 32'h89AB00EF, 4'hF, 0, 0, 3);
        write_check(5'h00, 32'h0000CD00, 4'h2, 0, 3, 0);
        read_check(5'h00, 32'h89ABCDEF, 0);
        write_check(5'h04, 32'h01234567, 4'hF, 0, 0, 0);
        write_check(5'h08, 32'h4B5A6978, 4'hF, 0, 0, 0);
        write_check(5'h0C, 32'h0F1E2D3C, 4'hF, 0, 0, 0);

        write_check(5'h10, 1, 4'h1, 0, 0, 0);
        read_check(5'h14, 1, 0);
        read_check(5'h14, 1, 0);
        read_check(5'h18, 32'h3C6A741D, 0);
        read_check(5'h1C, 32'hA90F90DB, 0);
        write_check(5'h18, 0, 4'hF, 2, 0, 0);
        read_check(5'h18, 32'h3C6A741D, 0);
        read_check(5'h1D, 0, 2);

        write_check(5'h00, 0, 4'hF, 0, 0, 0);
        write_check(5'h04, 0, 4'hF, 0, 0, 0);
        write_check(5'h08, 0, 4'hF, 0, 0, 0);
        write_check(5'h0C, 0, 4'hF, 0, 0, 0);
        write_check(5'h10, 1, 4'hF, 0, 0, 0);
        read_check(5'h14, 1, 0);
        read_check(5'h18, 32'h00000000, 0);
        read_check(5'h1C, 32'hFFFFFFFF, 0);

        @(negedge S_AXI_ACLK);
        S_AXI_ARESETN = 0;
        repeat (3) @(negedge S_AXI_ACLK);
        S_AXI_ARESETN = 1;
        read_check(5'h14, 0, 0);
        read_check(5'h1C, 0, 0);

        $display("PASS: AXI write order, byte strobes, backpressure, START/DONE, results and reset");
        $finish;
    end
endmodule