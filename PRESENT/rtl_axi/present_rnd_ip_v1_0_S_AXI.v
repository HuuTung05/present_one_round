`timescale 1ns/1ps

module present_rnd_ip_v1_0_S_AXI #(
    parameter integer C_S_AXI_DATA_WIDTH = 32,
    parameter integer C_S_AXI_ADDR_WIDTH = 5
) (
    input  wire S_AXI_ACLK,
    input  wire S_AXI_ARESETN,
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] S_AXI_AWADDR,
    input  wire [2:0] S_AXI_AWPROT,
    input  wire S_AXI_AWVALID,
    output wire S_AXI_AWREADY,
    input  wire [C_S_AXI_DATA_WIDTH-1:0] S_AXI_WDATA,
    input  wire [C_S_AXI_DATA_WIDTH/8-1:0] S_AXI_WSTRB,
    input  wire S_AXI_WVALID,
    output wire S_AXI_WREADY,
    output reg  [1:0] S_AXI_BRESP,
    output reg  S_AXI_BVALID,
    input  wire S_AXI_BREADY,
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] S_AXI_ARADDR,
    input  wire [2:0] S_AXI_ARPROT,
    input  wire S_AXI_ARVALID,
    output wire S_AXI_ARREADY,
    output reg  [C_S_AXI_DATA_WIDTH-1:0] S_AXI_RDATA,
    output reg  [1:0] S_AXI_RRESP,
    output reg  S_AXI_RVALID,
    input  wire S_AXI_RREADY
);
    localparam [1:0] OKAY = 2'b00, SLVERR = 2'b10;
    localparam [4:0] DATA_LO = 5'h00, DATA_HI = 5'h04,
                     KEY_LO  = 5'h08, KEY_HI  = 5'h0C,
                     CTRL    = 5'h10, STATUS  = 5'h14,
                     OUT_LO  = 5'h18, OUT_HI  = 5'h1C;

    reg [31:0] slv_reg0, slv_reg1, slv_reg2, slv_reg3;
    reg [63:0] data_snapshot, key_snapshot, result;
    reg busy, done;
    wire [63:0] round_result;

    present_round_80 round_core (
        .data_in(data_snapshot),
        .round_key(key_snapshot),
        .data_out(round_result)
    );

    reg aw_pending, w_pending;
    reg [C_S_AXI_ADDR_WIDTH-1:0] awaddr;
    reg [31:0] wdata;
    reg [3:0] wstrb;

    assign S_AXI_AWREADY = S_AXI_ARESETN && !aw_pending && !S_AXI_BVALID;
    assign S_AXI_WREADY  = S_AXI_ARESETN && !w_pending && !S_AXI_BVALID;
    assign S_AXI_ARREADY = S_AXI_ARESETN && !S_AXI_RVALID;

    wire write_commit = aw_pending && w_pending && !S_AXI_BVALID;
    wire start = write_commit && (awaddr == CTRL)
                 && wstrb[0] && wdata[0] && !busy;

    function [31:0] strobed_word;
        input [31:0] old_word, new_word;
        input [3:0] strobe;
        integer b;
        begin
            strobed_word = old_word;
            for (b = 0; b < 4; b = b + 1)
                if (strobe[b])
                    strobed_word[8*b +: 8] = new_word[8*b +: 8];
        end
    endfunction

    // Accept address and data independently, then commit the write.
    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            aw_pending <= 1'b0;
            w_pending <= 1'b0;
            awaddr <= 0;
            wdata <= 0;
            wstrb <= 0;
            S_AXI_BVALID <= 1'b0;
            S_AXI_BRESP <= OKAY;
            slv_reg0 <= 0;
            slv_reg1 <= 0;
            slv_reg2 <= 0;
            slv_reg3 <= 0;
        end else begin
            if (S_AXI_AWREADY && S_AXI_AWVALID) begin
                awaddr <= S_AXI_AWADDR;
                aw_pending <= 1'b1;
            end
            if (S_AXI_WREADY && S_AXI_WVALID) begin
                wdata <= S_AXI_WDATA;
                wstrb <= S_AXI_WSTRB;
                w_pending <= 1'b1;
            end
            if (S_AXI_BVALID && S_AXI_BREADY)
                S_AXI_BVALID <= 1'b0;

            if (write_commit) begin
                aw_pending <= 1'b0;
                w_pending <= 1'b0;
                S_AXI_BVALID <= 1'b1;
                S_AXI_BRESP <= OKAY;

                case (awaddr)
                    DATA_LO: slv_reg0 <= strobed_word(slv_reg0, wdata, wstrb);
                    DATA_HI: slv_reg1 <= strobed_word(slv_reg1, wdata, wstrb);
                    KEY_LO:  slv_reg2 <= strobed_word(slv_reg2, wdata, wstrb);
                    KEY_HI:  slv_reg3 <= strobed_word(slv_reg3, wdata, wstrb);
                    CTRL: if (wstrb[0] && wdata[0] && busy)
                              S_AXI_BRESP <= SLVERR;
                    default: S_AXI_BRESP <= SLVERR;
                endcase
            end
        end
    end

    // Latch the operands on START and capture the result one clock later.
    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            data_snapshot <= 0;
            key_snapshot <= 0;
            result <= 0;
            busy <= 1'b0;
            done <= 1'b0;
        end else if (start) begin
            data_snapshot <= {slv_reg1, slv_reg0};
            key_snapshot <= {slv_reg3, slv_reg2};
            busy <= 1'b1;
            done <= 1'b0;
        end else if (busy) begin
            result <= round_result;
            busy <= 1'b0;
            done <= 1'b1;
        end
    end

    // Decode read addresses and hold the response until the master accepts it.
    always @(posedge S_AXI_ACLK) begin
        if (!S_AXI_ARESETN) begin
            S_AXI_RVALID <= 1'b0;
            S_AXI_RDATA <= 0;
            S_AXI_RRESP <= OKAY;
        end else begin
            if (S_AXI_RVALID && S_AXI_RREADY)
                S_AXI_RVALID <= 1'b0;

            if (S_AXI_ARVALID && S_AXI_ARREADY) begin
                S_AXI_RVALID <= 1'b1;
                S_AXI_RRESP <= OKAY;

                case (S_AXI_ARADDR)
                    DATA_LO: S_AXI_RDATA <= slv_reg0;
                    DATA_HI: S_AXI_RDATA <= slv_reg1;
                    KEY_LO:  S_AXI_RDATA <= slv_reg2;
                    KEY_HI:  S_AXI_RDATA <= slv_reg3;
                    CTRL:    S_AXI_RDATA <= 0;
                    STATUS:  S_AXI_RDATA <= {30'b0, busy, done};
                    OUT_LO:  S_AXI_RDATA <= result[31:0];
                    OUT_HI:  S_AXI_RDATA <= result[63:32];
                    default: begin
                        S_AXI_RDATA <= 0;
                        S_AXI_RRESP <= SLVERR;
                    end
                endcase
            end
        end
    end
endmodule