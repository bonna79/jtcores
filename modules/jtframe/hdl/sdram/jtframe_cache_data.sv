/* SPDX-FileCopyrightText: 2026 Jose Tejada Gomez
 * SPDX-License-Identifier: GPL-3.0-or-later
 * Date: 16-4-2026 */

module jtframe_cache_data_ram #(parameter
    DW     = 8,
    ENDIAN = 0,
    AW0    = 0,
    ADDRW  = 8
)(
    input                   clk,
    input      [ADDRW-1:0]  req_addr,
    input      [15:0]       req_we,
    input      [127:0]      req_wdata,
    output     [127:0]      req_q,
    input      [ADDRW-1:0]  stream_addr,
    input      [15:0]       stream_we,
    input      [127:0]      stream_wdata,
    output     [127:0]      stream_q
);

localparam integer RAM32_AW     = ADDRW - AW0 + 2;
localparam integer RAM16_AW     = ADDRW - 1;
localparam integer RAM32_ENDIAN = DW == 32 ? ENDIAN : 0;

wire [15:0] req_q16, stream_q16;
wire [31:0] req_q0, req_q1, req_q2, req_q3;
wire [31:0] stream_q0, stream_q1, stream_q2, stream_q3;
wire [RAM32_AW-1:2] req_ram32_addr    = req_addr[ADDRW-1:AW0];
wire [RAM32_AW-1:2] stream_ram32_addr = stream_addr[ADDRW-1:AW0];
wire [RAM16_AW:1]   req_ram16_addr    = req_addr[ADDRW-1:1];
wire [RAM16_AW:1]   stream_ram16_addr = stream_addr[ADDRW-1:1];

assign req_q    = DW < 32 ? { 112'd0, req_q16 } :
                  { req_q3, req_q2, req_q1, req_q0 };
assign stream_q = DW < 32 ? { 112'd0, stream_q16 } :
                  { stream_q3, stream_q2, stream_q1, stream_q0 };

generate
if( DW >= 32 ) begin : g_data_ram32
    assign req_q16    = 16'd0;
    assign stream_q16 = 16'd0;
    jtframe_dual_ram32 #(
        .AW    ( RAM32_AW     ),
        .ENDIAN( RAM32_ENDIAN )
    ) u_data_ram0 (
        .clk0 ( clk                ),
        .data0( req_wdata[31:0]    ),
        .addr0( req_ram32_addr     ),
        .we0  ( req_we[3:0]        ),
        .q0   ( req_q0             ),
        .clk1 ( clk                ),
        .data1( stream_wdata[31:0] ),
        .addr1( stream_ram32_addr  ),
        .we1  ( stream_we[3:0]     ),
        .q1   ( stream_q0          )
    );
    if( DW >= 64 ) begin : g_data_ram64
        jtframe_dual_ram32 #(
            .AW    ( RAM32_AW ),
            .ENDIAN( 0        )
        ) u_data_ram1 (
            .clk0 ( clk                 ),
            .data0( req_wdata[63:32]    ),
            .addr0( req_ram32_addr      ),
            .we0  ( req_we[7:4]         ),
            .q0   ( req_q1              ),
            .clk1 ( clk                 ),
            .data1( stream_wdata[63:32] ),
            .addr1( stream_ram32_addr   ),
            .we1  ( stream_we[7:4]      ),
            .q1   ( stream_q1           )
        );
    end else begin : g_data_ram64_unused
        assign req_q1    = 32'd0;
        assign stream_q1 = 32'd0;
    end
    if( DW >= 128 ) begin : g_data_ram128
        jtframe_dual_ram32 #(
            .AW    ( RAM32_AW ),
            .ENDIAN( 0        )
        ) u_data_ram2 (
            .clk0 ( clk                 ),
            .data0( req_wdata[95:64]    ),
            .addr0( req_ram32_addr      ),
            .we0  ( req_we[11:8]        ),
            .q0   ( req_q2              ),
            .clk1 ( clk                 ),
            .data1( stream_wdata[95:64] ),
            .addr1( stream_ram32_addr   ),
            .we1  ( stream_we[11:8]     ),
            .q1   ( stream_q2           )
        );
        jtframe_dual_ram32 #(
            .AW    ( RAM32_AW ),
            .ENDIAN( 0        )
        ) u_data_ram3 (
            .clk0 ( clk                  ),
            .data0( req_wdata[127:96]    ),
            .addr0( req_ram32_addr       ),
            .we0  ( req_we[15:12]        ),
            .q0   ( req_q3               ),
            .clk1 ( clk                  ),
            .data1( stream_wdata[127:96] ),
            .addr1( stream_ram32_addr    ),
            .we1  ( stream_we[15:12]     ),
            .q1   ( stream_q3            )
        );
    end else begin : g_data_ram128_unused
        assign req_q2    = 32'd0;
        assign req_q3    = 32'd0;
        assign stream_q2 = 32'd0;
        assign stream_q3 = 32'd0;
    end
end else begin : g_data_ram16
    jtframe_dual_ram16 #(
        .AW    ( RAM16_AW ),
        .ENDIAN( 0        )
    ) u_data_ram (
        .clk0 ( clk                 ),
        .data0( req_wdata[15:0]     ),
        .addr0( req_ram16_addr      ),
        .we0  ( req_we[1:0]         ),
        .q0   ( req_q16             ),
        .clk1 ( clk                 ),
        .data1( stream_wdata[15:0]  ),
        .addr1( stream_ram16_addr   ),
        .we1  ( stream_we[1:0]      ),
        .q1   ( stream_q16          )
    );
    assign req_q0    = 32'd0;
    assign req_q1    = 32'd0;
    assign req_q2    = 32'd0;
    assign req_q3    = 32'd0;
    assign stream_q0 = 32'd0;
    assign stream_q1 = 32'd0;
    assign stream_q2 = 32'd0;
    assign stream_q3 = 32'd0;
end
endgenerate

endmodule

// Cache data RAM. With BANKW>0 the RAM is split in 2**BANKW banks selected by
// the top address bits, which hold the way number. Every bank is read at the
// same low address and the bank output is selected with the registered top
// bits, so the tag hit logic only drives that select register and not the
// address of the data RAM blocks. Writes on the req port are gated with
// req_wr_bank, which the controller drives from its registered address.
module jtframe_cache_data #(parameter
    DW     = 8,
    ENDIAN = 0,
    AW0    = 0,
    ADDRW  = 8,
    BANKW  = 0,
    BKW    = BANKW < 1 ? 1 : BANKW
)(
    input                   clk,
    input      [ADDRW-1:0]  req_addr,
    input      [BKW-1:0]    req_wr_bank,
    input      [15:0]       req_we,
    input      [127:0]      req_wdata,
    output     [127:0]      req_q,
    input      [ADDRW-1:0]  stream_addr,
    input      [15:0]       stream_we,
    input      [127:0]      stream_wdata,
    output     [127:0]      stream_q
);

generate
if( BANKW == 0 ) begin : g_single
    jtframe_cache_data_ram #(
        .DW    ( DW     ),
        .ENDIAN( ENDIAN ),
        .AW0   ( AW0    ),
        .ADDRW ( ADDRW  )
    ) u_ram (
        .clk         ( clk          ),
        .req_addr    ( req_addr     ),
        .req_we      ( req_we       ),
        .req_wdata   ( req_wdata    ),
        .req_q       ( req_q        ),
        .stream_addr ( stream_addr  ),
        .stream_we   ( stream_we    ),
        .stream_wdata( stream_wdata ),
        .stream_q    ( stream_q     )
    );
end else begin : g_banked
    localparam integer LOWW  = ADDRW - BANKW;
    localparam integer BANKS = 1 << BANKW;
    reg  [BANKW-1:0] req_bank_l, stream_bank_l;
    wire [BANKW-1:0] stream_bank = stream_addr[ADDRW-1 -: BANKW];
    // Stream writes (cache fills from the SDRAM) reach the RAM one clock
    // later through these registers, which breaks the long route from the
    // SDRAM data register at the FPGA pins to the RAM blocks. The controller
    // does not read on the stream port in the clock after a stream write.
    reg  [ADDRW-1:0] stream_waddr_r;
    reg  [15:0]      stream_we_r;
    reg  [127:0]     stream_wdata_r;
    wire [BANKW-1:0] stream_wbank_r = stream_waddr_r[ADDRW-1 -: BANKW];
    wire [ADDRW-1:0] stream_addr_eff = |stream_we_r ? stream_waddr_r : stream_addr;
    wire [127:0]     bank_req_q    [0:BANKS-1];
    wire [127:0]     bank_stream_q [0:BANKS-1];

    always @(posedge clk) begin
        req_bank_l     <= req_addr[ADDRW-1 -: BANKW];
        stream_bank_l  <= stream_bank;
        stream_waddr_r <= stream_addr;
        stream_we_r    <= stream_we;
        stream_wdata_r <= stream_wdata;
    end


    assign req_q    = bank_req_q[req_bank_l];
    assign stream_q = bank_stream_q[stream_bank_l];

    genvar k;
    for( k=0; k<BANKS; k=k+1 ) begin : g_bank
        jtframe_cache_data_ram #(
            .DW    ( DW     ),
            .ENDIAN( ENDIAN ),
            .AW0   ( AW0    ),
            .ADDRW ( LOWW   )
        ) u_ram (
            .clk         ( clk                                        ),
            .req_addr    ( req_addr[LOWW-1:0]                         ),
            .req_we      ( req_wr_bank == BANKW'(k) ? req_we : 16'd0  ),
            .req_wdata   ( req_wdata                                  ),
            .req_q       ( bank_req_q[k]                              ),
            .stream_addr ( stream_addr_eff[LOWW-1:0]                  ),
            .stream_we   ( stream_wbank_r == BANKW'(k) ? stream_we_r : 16'd0 ),
            .stream_wdata( stream_wdata_r                             ),
            .stream_q    ( bank_stream_q[k]                           )
        );
    end
end
endgenerate

endmodule
