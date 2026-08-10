module i2c_master(
    input clk,
    input rst,

    input start,          // Start a transaction
    input [7:0] num_bytes,
    input [6:0] addr,     // Slave address
    input rw,             // 0 = Write, 1 = Read
    input        tx_fifo_wr_en,

    input [7:0] tx_fifo_data,// Data to transmit
    input        rx_fifo_rd_en,
    output [7:0] rx_fifo_data_out,
    output reg [7:0] rx_data,

    output reg busy,
    output reg done,
    output reg ack_error,

    inout sda,
    output scl
);

wire [7:0] tx_fifo_data_out;
wire tx_fifo_empty, tx_fifo_full;
reg abc;
reg tx_fifo_rd_en;

FIFO8x8 tx_fifo(
    .clk(clk),
    .rst(rst),
    .wr_enb(tx_fifo_wr_en),
    .rd_enb(tx_fifo_rd_en),
    .data_in_F(tx_fifo_data),
    .data_out_F(tx_fifo_data_out),
    .full(tx_fifo_full),
    .empty(tx_fifo_empty),
    .almost_full(),
    .almost_empty(),
    .overflow(),
    .underflow()
);

wire rx_fifo_full, rx_fifo_empty;

reg rx_fifo_wr_en;
reg [7:0] rx_fifo_data_in;

FIFO8x8 rx_fifo(
    .clk(clk),
    .rst(rst),
    .wr_enb(rx_fifo_wr_en),
    .rd_enb(rx_fifo_rd_en),
    .data_in_F(rx_fifo_data_in),
    .data_out_F(rx_fifo_data_out),
    .full(rx_fifo_full),
    .empty(rx_fifo_empty),
    .almost_full(),
    .almost_empty(),
    .overflow(),
    .underflow()
);


wire [1:0]phase;
wire phase_tick;
reg enable,sda_drive_low;

assign scl = enable?((phase==1)||(phase==2)): 1'b1;
assign sda = sda_drive_low ? 1'b0 : 1'bz;




timing_generator tg (clk,rst,enable,phase,phase_tick);

reg [3:0]state,bit_count;
reg [7:0] shift_reg;
reg [7:0] byte_count;
reg load_wait;
parameter IDLE=4'b0000,START=4'b0001,SENDADD=4'b0010,ADDACK=4'b0011,SENDDATA=4'b0100,DATAACK=4'b0101,STOP1=4'b0110,STOP2=4'b0111,STARTHOLD=4'B1000,RECEIVEDATA=4'b1001,MASTERACK=4'b1010,LOADDATA = 4'b1011;

always@(posedge clk)
begin

if(rst) begin  
    state <= IDLE;
    enable <= 0;
    bit_count <= 0;
    sda_drive_low <= 0;
    busy<=0;
    done<=0;
    ack_error<=0; 
    rx_data <= 0;
    tx_fifo_rd_en <= 0;
    rx_fifo_wr_en <= 0;
    byte_count <= 0;
    load_wait<=0;
    abc<=0;
    end


else
   begin
    tx_fifo_rd_en <= 0;
rx_fifo_wr_en <= 0;
    case(state)
    IDLE: begin if(start) begin state<=START;sda_drive_low<=1;  end
          enable<=0; done<=0; 
          end

    
    START: begin busy<=1;ack_error <= 0;  byte_count <= 0; state<=STARTHOLD; end

    STARTHOLD: begin  enable<=1;shift_reg<={addr,rw};bit_count<=0;state<=SENDADD;  sda_drive_low <= ~addr[6];  end



    SENDADD:
    begin
        if (phase_tick) begin
    $display("phase=%0d bit=%0d shift_reg=%02h SDA=%b",
             phase, bit_count, shift_reg, sda);
end
   if(bit_count == 8 && phase_tick && phase == 2) begin state<=ADDACK; bit_count<=0;sda_drive_low<=0;end
   else if(phase_tick) begin
 
    case(phase)

        0:begin    
                        if(bit_count != 0)
                sda_drive_low <= ~shift_reg[7];
        end

        2:
            begin
                shift_reg <= shift_reg << 1;
                bit_count <= bit_count + 1;
            end

    endcase

       end
    end     

     


     ADDACK:begin
        if(phase_tick&& phase==2) begin
            ack_error<=sda;
           if(sda) state<=STOP1;
           else if(rw==0) begin if(tx_fifo_empty)
                               state <= STOP1;
                                  else begin
                                 tx_fifo_rd_en <= 1;
                                   state <= LOADDATA;
                               end 
                               end
           else begin state<=RECEIVEDATA;sda_drive_low<=0; end
          end   
     end  

LOADDATA:
begin
    $display("LOADDATA: tx_fifo_data_out=%02h", tx_fifo_data_out);
    if (!load_wait) begin
        tx_fifo_rd_en <= 0;
        load_wait <= 1;        // Wait one clock
    end
    else begin
        shift_reg <= tx_fifo_data_out;
        bit_count <= 0;
        load_wait <= 0;
        state <= SENDDATA;
    end
end

    RECEIVEDATA: 
          begin
            if (phase_tick && phase == 2) begin
    rx_data[7-bit_count] <= sda;

    if (bit_count == 7) begin
        bit_count <= 0;
        state <= MASTERACK;
    end
    else begin
        bit_count <= bit_count + 1;
    end
end
          end

     
    MASTERACK:
           begin
    if(phase_tick) begin
        case(phase)

       0: begin
         rx_fifo_data_in <= rx_data;

        if(!rx_fifo_full)
        rx_fifo_wr_en <= 1;
        else begin
        ack_error <= 1;
        state <= STOP1;
            end
    sda_drive_low <= (byte_count == num_bytes-1) ? 0 : 1;
end

        2:
            if(byte_count == num_bytes-1)
                state <= STOP1;
            else
            begin
                state <= RECEIVEDATA;
                byte_count <= byte_count + 1;
            end

        endcase
    end
       end
    
  
    SENDDATA:begin 
        abc<=1;
        if(bit_count == 8 && phase_tick && phase == 2) begin state<=DATAACK;sda_drive_low<=0;bit_count<=0; end
        else if(phase_tick)begin

        if (phase==0 && bit_count==0)
        $display("MASTER DRIVE time=%0t sda_drive_low=%b", $time, sda_drive_low);
            $display("SEND BYTE START: shift_reg=%02h", shift_reg);
            case(phase)
                 0: begin
                    
 if(bit_count==0)  $display("MASTER drives first bit=%b", shift_reg[7]);
  $display("DATA TX: bit=%0d shift_reg=%02h drive=%b",
             bit_count, shift_reg, shift_reg[7]);
            sda_drive_low <= ~shift_reg[7];
                 end
        2:
            begin
                $display("SHIFT: before=%02h", shift_reg);
                shift_reg <= shift_reg << 1;
                bit_count <= bit_count + 1;
            end
            endcase
        end
              end 



    DATAACK:begin
        if(phase_tick&& phase==2) begin
            ack_error<=sda;
           if(sda)
            state <= STOP1;
            else begin
             if(tx_fifo_empty)
             state <= STOP1;
           else begin
             tx_fifo_rd_en <= 1;
             state <= LOADDATA;
            end
           end

              end
        end



    STOP1  : begin 
        if(phase_tick && phase==0) sda_drive_low<=1;
        if(phase_tick && phase==2)begin sda_drive_low<=0;state<=STOP2;end
            end      


    
    STOP2:begin 
         if (phase_tick && phase==0) begin enable<=0;state<=IDLE;done<=1;busy<=0; end
          end
   default:state<=IDLE;

    endcase


end

end

endmodule

