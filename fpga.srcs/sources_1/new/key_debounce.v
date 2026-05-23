module key_debounce(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [4:0] btn_in,
    output reg  [4:0] btn_pulse
);

    reg [4:0] btn_d0, btn_d1, btn_stable;
    reg [19:0] cnt;
    reg  busy;
    wire [4:0] btn_change = btn_d1 ^ btn_stable;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            btn_d0 <= 5'b0; btn_d1 <= 5'b0; btn_stable <= 5'b0;
            cnt <= 0; busy <= 0; btn_pulse <= 5'b0;
        end else begin
            btn_d0 <= btn_in;
            btn_d1 <= btn_d0;
            if (busy) begin
                if (cnt == 20'd1_000_000) begin // 10 ms @ 100 MHz
                    busy <= 0;
                    btn_pulse <= btn_d1 & ~btn_stable; // 只输出上升沿单脉冲
                    btn_stable <= btn_d1;
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end else if (|btn_change) begin
                busy <= 1;
                cnt <= 0;
            end else begin
                btn_pulse <= 5'b0;
            end
        end
    end

endmodule