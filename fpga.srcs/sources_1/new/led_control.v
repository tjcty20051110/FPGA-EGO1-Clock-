module led_ctrl(
    input  wire       clk,
    input  wire       rst_n,
    input  wire [2:0] state,
    output reg  [7:0] led
);

    localparam ST_IDLE      = 3'd0;
    localparam ST_RUNNING   = 3'd1;
    localparam ST_STOPPED   = 3'd2;
    localparam ST_COUNTDOWN = 3'd3;
    localparam ST_CD_STOP   = 3'd4;
    localparam ST_LAP_VIEW  = 3'd5;

    reg [24:0] cnt;
    reg [2:0]  shift;
    reg        blink;

    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin cnt <= 0; shift <= 0; blink <= 0; end
        else if (cnt >= 25'd24_999_999) begin // 4 Hz
            cnt <= 0;
            shift <= shift + 1'b1;
            blink <= ~blink;
        end else cnt <= cnt + 1'b1;

    always @(*) begin
        case (state)
            ST_IDLE:      led = 8'b0000_0000;           // È«Ãð
            ST_RUNNING:   led = (8'b1 << shift);         // Á÷Ë®µÆ
            ST_STOPPED:   led = 8'b1111_1111;           // È«ÁÁ
            ST_COUNTDOWN: led = {8{blink}};             // ÉÁË¸
            ST_CD_STOP:   led = 8'b1010_1010;           // ½»Ìæ
            ST_LAP_VIEW:  led = 8'b1111_0000;           // °ëÁÁ
            default:      led = 8'b0;
        endcase
    end

endmodule