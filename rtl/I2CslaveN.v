module i2c_slave(
    input clk,
    input rst,

    inout sda,
    input scl,

    input rx_fifo_rd_en,
    output [7:0] rx_fifo_data_out,

    input tx_fifo_wr_en,
    input [7:0] tx_fifo_data,

    output reg busy,
    output reg done,
    output reg ack_error
);

reg abc;
reg sda_drive_low;
reg[3:0] state;
reg [7:0] gotadd,rxdata;
reg[3:0]count,byte_count;
reg [7:0] shift_reg;

wire [7:0] tx_fifo_data_out;
wire tx_fifo_empty, tx_fifo_full;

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



parameter NUMBYTE=4'd1,SLAVEADD=7'h55,START=4'b0000,RECEIVEADD=4'b0001,ADDACK=4'b0010,RECEIVEDATA=4'b0011,SLAVEACK=4'b0100,SENDDATA=4'b0101,DATAACK=4'b0110,STOP=4'b0111,ADDACK2=4'b1000,SLAVEACK2=4'b1001,LOADDATA=4'b1010;

assign sda = sda_drive_low ? 1'b0 : 1'bz;







wire start_detected = scl1 & sda_fall;
wire stop_detected  = scl1 & sda_rise;



reg sda0, sda1;
reg scl0, scl1;

always @(posedge clk) begin
    scl0 <= scl;
    scl1 <= scl0;
    sda0 <= sda;
    sda1 <= sda0;
end

wire scl_rise =  scl0 & ~scl1;
wire scl_fall = ~scl0 &  scl1;
wire sda_rise =  sda0 & ~sda1;
wire sda_fall = ~sda0 &  sda1;


always@(posedge clk)
begin
   if(rst) 
   begin
          state<=START;
          count<=0;
          byte_count<=0;
          tx_fifo_rd_en<=0;
          rx_fifo_wr_en<=0;
          rx_fifo_data_in<=0;
          gotadd<=0;
          rxdata<=0;
          sda_drive_low<=0;
          busy<=0;
          done<=0;
          ack_error <= 0;          
         abc<=0;
   end 

   else     
   begin
    tx_fifo_rd_en <= 0; 
    rx_fifo_wr_en <= 0;
    
     if(state == START) begin

        done <= 0;
        byte_count <= 0;

        if(start_detected) begin
            busy <= 1;
            ack_error <= 0;
            count <= 0;
             gotadd <= 8'h00;    
            state <= RECEIVEADD;
        end

    end
    
    if (stop_detected && state == STOP) begin
    done  <= 1;
    busy  <= 0;
    state <= START;
end

    if(scl_rise) begin
    case(state)
    //  START:     begin done<=0;
    //                   byte_count<=0;
                      
    //                   if(start_detected) begin  ack_error <= 0; busy<=1;state<=RECEIVEADD;  count <= 0;end
    //                   else state<=START;
    //             end
     

    RECEIVEADD:  
                 if(count<8)
                  begin
                   gotadd[7-count] <= sda1;
                   count <= count+1;
                  end
                 else
                  begin
                    $display("%0t SLAVE gotadd = %02h  addr=%02h rw=%b",
                 $time,
                 gotadd,
                 gotadd[7:1],
                 gotadd[0]);

                   count <= 0;
                   state <= ADDACK;
                 end  
     
     ADDACK:    begin
                      if(gotadd[7:1]==SLAVEADD) begin  
                                                      state<=ADDACK2;
                                                     
                                                end                                
                      else begin state<=START;busy <= 0; end
                end 

     ADDACK2:   begin
                         if(gotadd[0]==0) begin
           $display("ADDACK2 rise time=%0t sda=%b", $time, sda);
        count <= 0;
        state <= RECEIVEDATA;
    end
                                                
                     else begin 
                        
                        if(tx_fifo_empty) begin state<=STOP; end
                        else begin state<=LOADDATA;;tx_fifo_rd_en<=1; end
                          end      
                end

// RECEIVEDATA: begin
//     abc<=1;
//     rx_fifo_wr_en <= 0;
//    $display("RECEIVEDATA rise time=%0t count=%0d", $time,count);
//     if (count == 8) begin
//         $display("FINAL RXDATA = %02h", rxdata);
//         rx_fifo_data_in <= rxdata;
//         rxdata <= 8'd0;
//         state <= SLAVEACK;
//         count <= 0;
//     end
//     else begin
        

//         rxdata[7-count] <= sda;
//         $strobe("count=%0d rxdata=%02h", count, rxdata);
//         count <= count + 1;
//     end
// end
      SLAVEACK:  begin
                    
                     if(!rx_fifo_full)begin rx_fifo_wr_en<=1;byte_count<=byte_count+1;state<=SLAVEACK2;end end
                
                

      SLAVEACK2: begin
        if(byte_count==NUMBYTE) begin state<=STOP; end
         else begin         state<=RECEIVEDATA;
                  
                  count <= 0;
                end    
      end      


      LOADDATA:
               begin
                   tx_fifo_rd_en <= 0;
                   shift_reg <= tx_fifo_data_out;
                   count <= 0;
                   state <= SENDDATA;
                end 

      SENDDATA: begin 
                    tx_fifo_rd_en<=0; 
                    if(count==8)begin state<=DATAACK;count<=0; end
                    else begin count<=count+1;shift_reg <= shift_reg << 1; end
                end  

      DATAACK:  begin
                    ack_error<=sda1;
                    if(sda1)begin
                     state <= STOP;
                    
                           end
                    else begin
                        if(tx_fifo_empty)
                           begin state <= STOP; end
                        else begin
                              tx_fifo_rd_en <= 1;
                              state <= LOADDATA;
                             end
                               end

                end 

    //    STOP: begin 
    //           if(stop_detected) begin     done<=1;busy<=0; state<=START; end
    //          end
                                              
    endcase
    end
  

        if(scl_fall)
        begin
          case(state)
     START:     begin 
                      sda_drive_low<=0;
                      
                      
                end
   
     
     ADDACK:    begin
                      if(gotadd[7:1]==SLAVEADD) begin  
                                                      
                                                      sda_drive_low<=1;
                                                end                                
                      else begin sda_drive_low<=0; end
                end 

     ADDACK2:   begin
                     if(gotadd[0]==0) begin 
                        sda_drive_low<=0;
                        end
                                                
                     else begin 
                        sda_drive_low<=0;
                         end
                         
                 end


     RECEIVEDATA:begin
                     
                        abc<=1;
    rx_fifo_wr_en <= 0;
    $display("time=%0t scl=%b sda=%b", $time, scl, sda);
   $display("RECEIVEDATA rise time=%0t count=%0d", $time,count);
    if (count == 8) begin
        $display("FINAL RXDATA = %02h", rxdata);
        sda_drive_low<=0;
        rx_fifo_data_in <= rxdata;
        rxdata <= 8'd0;
        state <= SLAVEACK;
        count <= 0;
    end
    else begin
        

        rxdata[7-count] <= sda;
        $strobe("count=%0d rxdata=%02h", count, rxdata);
        count <= count + 1;
    end
end
                     

      SLAVEACK:  begin
                    
                     if(!rx_fifo_full)begin sda_drive_low <= 1;end 
                
                end 

      SLAVEACK2: begin
                 
                  sda_drive_low<=0;
                  
                end           

      SENDDATA: begin 
                   
                    if(count==8)begin sda_drive_low<=0; end
                    else begin sda_drive_low<=~shift_reg[7];;end
                end  

      DATAACK:  begin
                    
                    if(sda1)begin
                     
                     sda_drive_low<=0; 
                           end
                    else begin
                        if(tx_fifo_empty)
                           sda_drive_low<=0; end
                    
                              

                end 

      
                                                             
    endcase
        end
    end
end
// always @(posedge clk) begin
//     if (rx_fifo_rd_en) begin
//         $display("%0t SLAVE RXFIFO rd=%b empty=%b count=%0d front=%0d rear=%0d",
//                  $time,
//                  rx_fifo_rd_en,
//                  rx_fifo_empty,
//                  rx_fifo.count,
//                  rx_fifo.front,
//                  rx_fifo.rear);
//     end
// end

always @(posedge clk) begin
    if (rx_fifo_rd_en)
        $display("%0t SLAVE PORT rx_fifo_rd_en HIGH", $time);
end
always @(rx_fifo_rd_en)
    $display("%0t slave input changed to %b",
             $time,
             rx_fifo_rd_en);

endmodule