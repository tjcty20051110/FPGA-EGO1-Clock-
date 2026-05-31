module key_debounce(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [4:0] btn_in,
    output reg  [4:0] btn_pulse
);

    reg [4:0] btn_d0, btn_d1, btn_stable;
    reg [20:0] cnt;                 // 加长到 20ms
    reg  busy;
    reg [4:0] btn_latched;          // 新增：busy期间锁存最高电平
    wire [4:0] btn_change = btn_d1 ^ btn_stable;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            btn_d0 <= 5'b0; btn_d1 <= 5'b0; btn_stable <= 5'b0;
            cnt <= 0; busy <= 0; btn_pulse <= 5'b0;
            btn_latched <= 5'b0;
        end else begin
            btn_d0 <= btn_in;
            btn_d1 <= btn_d0;

            if (busy) begin
                // 在消抖窗口内持续锁存高电平（防止结束时恰好采样到低电平）
                btn_latched <= btn_latched | btn_d1;
                if (cnt == 21'd2_000_000) begin // 20 ms @ 100 MHz
                    busy <= 0;
                    btn_pulse <= btn_latched & ~btn_stable; // 用锁存值
                    btn_stable <= btn_latched;
                    btn_latched <= 5'b0;
                end else begin
                    cnt <= cnt + 1'b1;
                end
            end else if (|btn_change) begin
                busy <= 1;
                cnt <= 0;
                btn_latched <= btn_d1;
            end else begin
                btn_pulse <= 5'b0;
            end
        end
    end

endmodule