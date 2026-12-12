module hex2sevseg(
  input [3:0] x,
  output reg [6:0] ca
);
  always @(*) begin
    case (x)
      4'h0: ca = 7'b0000001;
      4'h1: ca = 7'b1001111;
      4'h2: ca = 7'b0010010;
      4'h3: ca = 7'b0000110;
      4'h4: ca = 7'b1001100;
      4'h5: ca = 7'b0100100;
      4'h6: ca = 7'b0100000;
      4'h7: ca = 7'b0001111;
      4'h8: ca = 7'b0000000;
      4'h9: ca = 7'b0000100;
      4'hA: ca = 7'b0001000;
      4'hB: ca = 7'b1100000;
      4'hC: ca = 7'b0110001;
      4'hD: ca = 7'b1000010;
      4'hE: ca = 7'b0110000;
      4'hF: ca = 7'b0111000;
    endcase
  end
endmodule

module clk_enable(
  input clk, rst,
  output reg clk_en
);

// 100 MHz -> 1 kHz: divide by 100,000
// log2(100,000) = 17
reg [16:0] count; 
  
always @(posedge clk or posedge rst) begin
  if (rst) begin
    count <= 0;
    clk_en <= 0;
  end else if (count == 99999) begin
    count <= 0;
    clk_en <= 1;
  end else begin
    count <= count + 1;
    clk_en <= 0;
  end
end

endmodule

module anode_driver(
  input wire clk, clk_en, rst,
  output reg [1:0] S,
  output reg [3:0] AN
);

always @(posedge clk or posedge rst) begin
  if (rst)
    S <= 0;
  else if (clk_en)
    S <= S + 1;
end

always @(*) begin
  case (S)
    2'b00: AN = 4'b1110;
    2'b01: AN = 4'b1101;
    2'b10: AN = 4'b1011;
    2'b11: AN = 4'b0111;
  endcase
end

endmodule

module display(
  input clk, input rst,
  input [3:0] Dig1, Dig2, Dig3, Dig4,
  output [3:0] AN,
  output [6:0] CA
);

wire clk_en;
wire [1:0] S;
reg [3:0] x;

clk_enable u1 (
  .clk(clk),
  .rst(rst),
  .clk_en(clk_en)
);

anode_driver u2 (
  .clk(clk),
  .rst(rst),
  .clk_en(clk_en),
  .S(S),
  .AN(AN)
);

always @(*) begin
  case (S)
    2'b00: x = Dig1;
    2'b01: x = Dig2;
    2'b10: x = Dig3;
    2'b11: x = Dig4;
  endcase
end

hex2sevseg u3 (
  .x(x),
  .ca(CA)
);

endmodule

module square_wave_generator #( 
    parameter integer CLK_HZ = 100_000_000, 
    parameter integer OUT_HZ = 1 //200_000 
)( 
    input  wire clk, 
    input  wire reset, 
    output reg  square_wave 
); 
    localparam integer HALF_PERIOD_COUNT = CLK_HZ / (2 * OUT_HZ); 

    reg [31:0] counter; 

    always @(posedge clk or posedge reset) begin 
        if (reset) begin 
            counter     <= 32'd0; 
            square_wave <= 1'b0; 
        end 
        else if (counter == HALF_PERIOD_COUNT - 1) begin 
            counter     <= 32'd0; 
            square_wave <= ~square_wave; 
        end 
        else begin 
            counter <= counter + 1'b1;
        end
    end
endmodule

module vm(
  input clk, rst,
  BTNL, // nickel (5c)
  BTNC, // dime (10c)
  BTNR, // quarter (25c)
  input [3:0] product,

  // display outputs
  output reg [3:0] balance_tens,
  output reg [3:0] balance_ones,
  output reg [3:0] cost_tens,
  output reg [3:0] cost_ones,
  // product dispensing LED
  output reg [3:0] dispense
);
  
  parameter S0=4'd0, S5=4'd1, S10=4'd2, S15=4'd3, S20=4'd4, S25=4'd5, S30=4'd6, 
     S35=4'd7,
	C0=4'd8, C5=4'd9, C10=4'd10, C15=4'd11, C20=4'd12;
  reg [3:0] state, next_state;
  reg [5:0] current_balance;
  reg [5:0] coin_value;
  reg [5:0] selected_cost;
  reg [5:0] change_amount;

  // decode inputs
  always @(*) begin
    case ({BTNR, BTNC, BTNL})
      3'b001: coin_value = 6'd5;
      3'b010: coin_value = 6'd10;
      3'b100: coin_value = 6'd25;
      default: coin_value = 6'd0;
    endcase

    case (product)
      4'b0001: selected_cost = 6'd15;
      4'b0010: selected_cost = 6'd20;
      4'b0100: selected_cost = 6'd25;
      4'b1000: selected_cost = 6'd30;
      default: selected_cost = 6'd0;
    endcase

    case (state)
      S0: current_balance = 6'd0;
      S5: current_balance = 6'd5;
      S10: current_balance = 6'd10;
      S15: current_balance = 6'd15;
      S20: current_balance = 6'd20;
      S25: current_balance = 6'd25;
      S30: current_balance = 6'd30;
      S35: current_balance = 6'd35;
      default: current_balance = 6'd0;
    endcase
  end

  // next state logic
  always @(*) begin
    next_state = state;
    change_amount = 6'd0;

    case (state)
      // deposit
      S0, S5, S10, S15, S20, S25, S30, S35: begin
        if (coin_value != 0) begin     
          if (current_balance + coin_value >= 35)
            next_state = S35;
          else begin
            case (current_balance + coin_value)
              6'd0:  next_state = S0;
              6'd5:  next_state = S5;
              6'd10: next_state = S10;
              6'd15: next_state = S15;
              6'd20: next_state = S20;
              6'd25: next_state = S25;
              6'd30: next_state = S30;
              default: next_state = S35;
            endcase
          end  
        end
        
        // Product selection
            
        else if (selected_cost != 0 && current_balance >= selected_cost) begin     
          change_amount = current_balance - selected_cost;          
          case (change_amount)                
            6'd0:  next_state = C0;
            6'd5:  next_state = C5;
            6'd10: next_state = C10;
            6'd15: next_state = C15;
            6'd20: next_state = C20;
            default: next_state = S0;
          endcase
        end  
      end

      // Change states: return to idle
      C0, C5, C10, C15, C20: begin
        next_state = S0;
      end
      default: next_state = S0;
    endcase
  end

  // state register
  always @(posedge clk) begin
    if (rst)
      state <= S0;
    else
      state <= next_state;
  end

  // output logic
  always @(*) begin
    // default
    balance_tens = 4'd0;
    balance_ones = 4'd0;
    cost_tens = 4'd0;
    cost_ones = 4'd0;
    dispense = 4'b0000;

    cost_tens = selected_cost / 10;
    cost_ones = selected_cost % 10;

    case (state)  
      S0, S5, S10, S15, S20, S25, S30, S35: begin    
        balance_tens = current_balance / 10;
        balance_ones = current_balance % 10;

        // Activate product LED if sufficient funds
        if (selected_cost != 0 && current_balance >= selected_cost)      
          dispense = product;
        end

        // Change states: display change amount
        C0:  begin balance_tens = 4'd0; balance_ones = 4'd0; end
        C5:  begin balance_tens = 4'd0; balance_ones = 4'd5; end
        C10: begin balance_tens = 4'd1; balance_ones = 4'd0; end
        C15: begin balance_tens = 4'd1; balance_ones = 4'd5; end
        C20: begin balance_tens = 4'd2; balance_ones = 4'd0; end

        default: begin
            balance_tens = 4'd0;
            balance_ones = 4'd0;
        end
    endcase
  end
endmodule

module display_top(
  input clk, // 100 MHz clock, W5
  input rst, //BTND maybe

  input wire BTNL, //nickel 5
  input wire BTNC, //dime 10
  input wire BTNR, //quarter 25

  input wire [3:0] SW, //product

  output wire [3:0] an,
  output wire [6:0] ca,
  output wire dp,

  output wire [3:0] LD //dispense LEDs
);
  wire count_clk; // 1 Hz clock

  // vm outputs (BCD)
  wire [3:0] balance_tens;
  wire [3:0] balance_ones;
  wire [3:0] cost_tens;
  wire [3:0] cost_ones;

  square_wave_generator #(.OUT_HZ(1)) slow_clock(
    .clk(clk),
    .reset(rst),    
    .square_wave(count_clk)
  );

  vm vend(
    .clk(count_clk),
    .reset(clear),

    .BTNL(BTNL),
    .BTNC(BTNC),
    .BTNR(BTNR),
    .SW(SW),
    .balance_tens(balance_tens),
    .balance_ones(balance_ones),
    .cost_tens(cost_tens),
    .cost_ones(cost_ones),
    .dispense(LD)
  );

  display disp(
    .clk(clk),
    .clr(clear),
    .Dig1(balance_tens),
    .Dig2(balance_ones),
    .Dig3(cost_tens),
    .Dig4(cost_ones),
    .AN(an),
    .CA(ca),
    .dp(dp)
  );

