/* SPDX-FileCopyrightText: 2026 Jose Tejada Gomez
 * SPDX-License-Identifier: GPL-3.0-or-later
 * Date: 12-12-2026 */

// Keeps the BIOS "CP SYSTEM III" boot logo on screen for HOLD_FRAMES frames.
// After reset the screen stays black until the BIOS draws the logo, which is
// the first non-black picture. The original BIOS clears it after ~2 frames.
// Once the first non-black pixel is seen, the SH-2 clock enable is gated
// until HOLD_FRAMES vertical blanks have passed. Video, DMA and sound keep
// running, so the logo stays on screen. It only happens once after each reset.

module jtcps3_logo_hold #(
    parameter [7:0] HOLD_FRAMES = 8'd180 // 3.02 s at 59.5995 Hz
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

reg  [1:0] st;
reg  [7:0] frames;
reg        lvbl_l, hold, hold_s;
wire       lit = lhbl && lvbl && (red!=0 || green!=0 || blue!=0);

always @(posedge clk) begin
    if( rst ) begin
        st     <= WAIT_LOGO;
        frames <= 0;
        hold   <= 0;
        lvbl_l <= 0;
    end else begin
        lvbl_l <= lvbl;
        case( st )
            WAIT_LOGO: if( lit ) begin
                st   <= enable ? HOLD : DONE;
                hold <= enable;
            end
            HOLD: begin
                if( lvbl_l && !lvbl ) begin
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
