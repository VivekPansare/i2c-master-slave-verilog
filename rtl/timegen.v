module timing_generator(
    input  clk,
    input  rst,
    input  enable,

    
    output reg [1:0] phase,
    output reg phase_tick
);

reg [6:0]count;



always@(posedge clk or posedge rst)
begin 
    phase_tick<=0;
    if(rst) begin  phase<=0; phase_tick<=0;count<=0; end
    else if(enable) begin
    if(count==124) begin 
        phase_tick<=1; count<=0;
        if(phase==3)
         begin phase<=0;
         end
        else 
         begin 
        phase<=phase+1;
         end
         end
    else count<=count+1;
    end
    
    else begin
        phase <= 0;
    count <= 0;
    phase_tick <= 0;
    end
end



endmodule