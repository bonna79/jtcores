/* SPDX-FileCopyrightText: 2026 Jose Tejada Gomez
 * SPDX-License-Identifier: GPL-3.0-or-later
 * Date: 12-12-2026 */

// Keeps the BIOS "CP SYSTEM III" boot logo on screen for HOLD_FRAMES frames.
// The original BIOS clears it after ~2 frames. The logo is detected as the
// first frame with at least MIN_LIT yellow pixels (red and green at half
// scale or more, blue below), once SKIP_FRAMES frames have passed since
// reset. On MiSTer the first frame after the ROM download is a full white or
// green screen, ~1.65 s before the logo; the skip and the colour test keep it
// from starting the hold.
// From the next vertical blank, the SH-2 clock enable is gated until
// HOLD_FRAMES vertical blanks have passed. Video, DMA and sound keep running,
// so the logo stays on screen. It only happens once after each reset.

module jtcps3_logo_hold #(
    parameter [7:0]  HOLD_FRAMES = 8'd180,   // 3.02 s at 59.5995 Hz
    parameter [11:0] MIN_LIT     = 12'd1000, // yellow pixels in one frame
    parameter [7:0]  SKIP_FRAMES = 8'd30,    // frames ignored after reset
    parameter        PXL_DIV     = 14        // clk cycles per pixel
)(
    input            rst,
    input            clk,
    input            lhbl,
    input            lvbl,
    input      [4:0] red,
    input      [4:0] green,
    input      [4:0] blue,
    input            enable,
    // clk48 domain
    input            clk48,
    output reg       hold48
);

localparam [1:0] WAIT_LOGO = 2'd0,
                 HOLD      = 2'd1,
                 DONE      = 2'd2;
localparam [19:0] MIN_CNT  = MIN_LIT * PXL_DIV;

reg  [ 1:0] st;
reg  [ 7:0] frames;
reg  [19:0] lit_cnt;
reg         lvbl_l, hold, hold_s;
reg  [ 7:0] skip;
wire        bright   = lhbl && lvbl && red[4] && green[4] && !blue[4];
wire        vb_start = lvbl_l && !lvbl;

always @(posedge clk) begin
    if( rst ) begin
        st      <= WAIT_LOGO;
        frames  <= 0;
        hold    <= 0;
        lvbl_l  <= 0;
        lit_cnt <= 0;
        skip    <= 0;
    end else begin
        lvbl_l <= lvbl;
        case( st )
            WAIT_LOGO: begin
                if( bright && lit_cnt != 20'hfffff ) lit_cnt <= lit_cnt + 20'd1;
                if( vb_start ) begin
                    lit_cnt <= 0;
                    if( skip != SKIP_FRAMES ) skip <= skip + 8'd1;
                    if( lit_cnt >= MIN_CNT && skip == SKIP_FRAMES ) begin
                        st   <= enable ? HOLD : DONE;
                        hold <= enable;
                    end
                end
            end
            HOLD: begin
                if( vb_start ) begin
                    frames <= frames + 8'd1;
                    if( frames == HOLD_FRAMES-8'd1 ) begin
                        st   <= DONE;
                        hold <= 0;
                    end
                end
            end
            default: hold <= 0;
        endcase
    end
end

// hold changes once per frame at most, a two-flop synchronizer is enough
always @(posedge clk48) begin
    hold_s <= hold;
    hold48 <= hold_s;
end

endmodule
