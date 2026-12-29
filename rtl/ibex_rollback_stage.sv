// Ibex rollback module
// This module compares two sets of core outputs. There is no hierarchy between cores anymore.
// In case of mismatch, both cores are rolled back
// to execute again the instruction.

module ibex_rollback_stage import ibex_pkg::*;
#(
  parameter int unsigned MismatchCounterLen = 3,
  parameter logic [MismatchCounterLen-1:0] MismatchCounterThreshold = '1,
  parameter int unsigned DataWidth = 32,
  parameter int unsigned CapWidth = ibex_cheriot_pkg::REGCAP_W

  // parameter int unsigned RegFileDataWidth = 32,
  // parameter bit RegFileECC = 1'b0

)
(
  input logic clk_i,
  input logic rst_ni,

  output logic rb_committed_o, // stalls ID/EX and hinders writes to RF

  // This core's signals
  input  logic [4:0]              raddr_a_i,
  input  logic [DataWidth-1:0]    rdata_a_o,
  input  logic [CapWidth-1:0]     rcap_a_o,
  input  logic [4:0]              raddr_b_i,
  input  logic [DataWidth-1:0]    rdata_b_o,
  input  logic [CapWidth-1:0]     rcap_b_o,
  input  logic [4:0]              waddr_a_i,
  input  logic [DataWidth-1:0]    wdata_a_i,
  input  logic [CapWidth-1:0]     wcap_a_i,
  input  logic                    we_a_i,
  
  // External core's signals
  input  logic [4:0]              ext_raddr_a_i,
  input  logic [DataWidth-1:0]    ext_rdata_a_o,
  input  logic [CapWidth-1:0]     ext_rcap_a_o,
  input  logic [4:0]              ext_raddr_b_i,
  input  logic [DataWidth-1:0]    ext_rdata_b_o,
  input  logic [CapWidth-1:0]     ext_rcap_b_o,
  input  logic [4:0]              ext_waddr_a_i,
  input  logic [DataWidth-1:0]    ext_wdata_a_i,
  input  logic [CapWidth-1:0]     ext_wcap_a_i,
  input  logic                    ext_we_a_i,

  input logic new_instr_i,

  // Core's modus :
  // b01 split mode : independant core
  // b10 locked mode : main core, executes first
  // b11 locking mode : shadow core, executes after
  input lockstep_t csr_lockstep_i,
  
  // Rollback lines
  input logic [1:0] ext_rb_trig_i, // rollback triggers from outside : either other core triggers rb or an external hw triggers rb
  output logic core_rb_trig_o, // internal rollback line

  // Log information
  // TODO log also:
  // - the erroneous instruction.
  // - the core's identificator.
  output logic [MismatchCounterLen-1:0] mismatch_cnt_o

  // Alerts
  // output logic                         alert_minor_o,
  // output logic                         alert_major_internal_o,
  // output logic                         alert_major_bus_o
);

   // TODO add a Buffer. This Buffer can be used or bypassed.
   // It depends if the core is the locked main or the locked shadow.
   // Also if the core is split, then it does not need to use the buffer


  // --- Signals to compare --- //
  // This structure contains the signals to compare between both cores.
  // It covers the essential signals to/from Instruction Memory (IM), Register File (RF), Load-Store Unit (LSU) and Control & Status Registers (CSR).
  typedef struct packed {
     // TODO:
    // To/from Instr. Mem.
    // To/from LSU 
    // To/from CSR 
   
    // To/from RF
    logic [4:0]           raddr_a_i;
    logic [DataWidth-1:0] rdata_a_o;
    logic [CapWidth-1:0]  rcap_a_o;
    logic [4:0]           raddr_b_i;
    logic [DataWidth-1:0] rdata_b_o;
    logic [CapWidth-1:0]  rcap_b_o;
    logic [4:0]           waddr_a_i;
    logic [DataWidth-1:0] wdata_a_i;
    logic [CapWidth-1:0]  wcap_a_i;
    logic                 we_a_i;
  } core_signals_t;

  core_signals_t this_core_signals;
  assign this_core_signals.raddr_a_i    = raddr_a_i;
  assign this_core_signals.rdata_a_o    = rdata_a_o;
  assign this_core_signals.rcap_a_o     = rcap_a_o;
  assign this_core_signals.raddr_b_i    = raddr_b_i;
  assign this_core_signals.rdata_b_o    = rdata_b_o;
  assign this_core_signals.rcap_b_o     = rcap_b_o;
  assign this_core_signals.waddr_a_i    = waddr_a_i;
  assign this_core_signals.wdata_a_i    = wdata_a_i;
  assign this_core_signals.wcap_a_i     = wcap_a_i;
  assign this_core_signals.we_a_i       = we_a_i;

  core_signals_t ext_core_signals;
  assign ext_core_signals.raddr_a_i    = ext_raddr_a_i;
  assign ext_core_signals.rdata_a_o    = ext_rdata_a_o;
  assign ext_core_signals.rcap_a_o     = ext_rcap_a_o;
  assign ext_core_signals.raddr_b_i    = ext_raddr_b_i;
  assign ext_core_signals.rdata_b_o    = ext_rdata_b_o;
  assign ext_core_signals.rcap_b_o     = ext_rcap_b_o;
  assign ext_core_signals.waddr_a_i    = ext_waddr_a_i;
  assign ext_core_signals.wdata_a_i    = ext_wdata_a_i;
  assign ext_core_signals.wcap_a_i     = ext_wcap_a_i;
  assign ext_core_signals.we_a_i       = ext_we_a_i;
  
  // TODO: handle this stuff too.
  assign mismatch_cnt_o = '0;
  assign core_rb_trig_o = '0;


  // --- Rollback FSM --- //
  typedef enum logic [1:0] {
    START,
    STALL_ID,
    HANDLE_RB,
    FREE_ID
  } rb_state_e;

  logic id_ex_stall, restart_counter;
  rb_state_e current_state, next_state;

  // Combinational logic block
  always_comb begin
      // Default assignment prevents latches
      next_state = current_state;
      id_ex_stall = 1'b0;

      case (current_state)
          START: if (new_instr_i) begin
            next_state = STALL_ID;
            id_ex_stall = 1'b1;
          end                   
          STALL_ID: begin
            id_ex_stall = 1'b1;
            if (counter == 10) begin
              next_state = HANDLE_RB;
            end
          end
          HANDLE_RB: begin 
            next_state = FREE_ID;
          end
          FREE_ID: if(new_instr_i) begin
              next_state = STALL_ID;
              id_ex_stall = 1'b1;
          end
          default: begin
            next_state = START;
          end
      endcase
  end

  // Sequential logic block for state storage
  always_ff @(posedge clk_i or negedge rst_ni) begin
      if (!rst_ni) current_state <= START;  // Asynchronous reset to known state
      else        current_state <= next_state;
  end

  // Combinational output logic (Moore machine)
  always_comb begin
      // Default outputs
      restart_counter = 1'b0;

      case (current_state)
          START: begin
                restart_counter = 1'b0;
              end
          STALL_ID: begin
                restart_counter = 1'b1;
              end
          HANDLE_RB: begin
                restart_counter = 1'b0;
              end
          FREE_ID: begin
                restart_counter = 1'b0;
              end
          default: begin
               restart_counter = 1'b0;
              end
      endcase
  end 
 
  int unsigned counter;
  always_ff @(posedge clk_i or negedge rst_ni) begin
     if(!rst_ni) begin
        counter <= 0;
      end
    else begin
      if(restart_counter) begin
        counter <= counter + 1;
      end else begin 
        counter <= 0;
      end
    end
  end

  assign rb_committed_o = ~id_ex_stall;


  // // --- Stalling ID/EX stage --- //
  // // When a new instruction has arrived in the ID/EX stage and as long as this same
  // // instruction has not been validated by the rollback stage, the ID/EX stage is stalled.

  // logic id_ex_stall_start_d, id_ex_stall_start_q;
  
  // // Only when a new instruction arrives, can I update the stall signal
  // always_ff @(posedge clk_i or negedge rst_ni) begin
  //   if(!rst_ni) begin
  //       id_ex_stall_start_q <= 1'b0;
  //     end
  //   else begin
  //     id_ex_stall_start_q <= id_ex_stall_start_d;
  //   end
  // end

  // always_comb begin
  //   // Start stalling ID/EX as soon as a new instr arrives
  //   if(new_instr_i && ~id_ex_stall_start_q) begin
  //     id_ex_stall_start_d = 1'b1;
  //   end else if(id_ex_stall_stop) begin
  //     id_ex_stall_start_d = 1'b0;
  //   end else begin
  //     id_ex_stall_start_d = id_ex_stall_start_d;
  //   end
  // end


  // // --- Committing (or not) an instruction --- //
  // // If the ID/EX stage is stalled, its time to compare the results of both cores.
  // // Are the results equal ?
  // // Yes : stop stalling.
  // // No : continue stalling.

  // logic id_ex_stall_stop;

  // // Stall each instruction decode for extra cycles
  // int unsigned i, j;
  // always_ff @(posedge clk_i or negedge rst_ni) begin
  //    if(!rst_ni) begin
  //       i <= 0;
  //     end
  //   else begin
  //     if(i < 3) begin
  //       i <= i + 1;
  //     end else if(i >= 3 && i < 4) begin
  //       i <= i + 1;
  //     end else begin 
  //       i <= 0;
  //     end
  //   end
  // end
  // always_comb begin
  //   // Default values
  //   id_ex_stall_stop = 1'b0;
  //   // Stop stalling the ID/EX stage if the outputs of both cores
  //   // are equal.
  //   if(id_ex_stall_start_q) begin
  //     if(i >= 3) begin
  //       id_ex_stall_stop = 1'b1;

  //     // if(this_core_signals == ext_core_signals) begin
  //     //   id_ex_stall_stop = 1'b1; 
  //     end else begin
  //       id_ex_stall_stop = 1'b0;
  //     end
  //   end
  // end


  // core_outputs_t [7:0] outputs_fifo;
    
  // // --- Manage FIFO --- //



  //   // --- Delay MAIN core outputs --- //
  //   // If the core mode is Main, then its outputs need to be delayed to synchronize
  //   // for the latter output mismatch detection.

  //   always_comb begin
  //       if(csr_lockstep_i.core_mode == 2'b01) begin
  //         case(csr_lockstep_i.lockstep_delay)
  //           3'b000: outputs_delayed_i = outputs_fifo [7];
  //           3'b001: outputs_delayed_i = outputs_fifo [6];
  //           3'b010: outputs_delayed_i = outputs_fifo [5];
  //           3'b011: outputs_delayed_i = outputs_fifo [4];
  //           3'b100: outputs_delayed_i = outputs_fifo [3];
  //           3'b101: outputs_delayed_i = outputs_fifo [2];
  //           3'b110: outputs_delayed_i = outputs_fifo [1];
  //           3'b111: outputs_delayed_i = outputs_fifo [0];
  //         endcase 
  //       end else begin
  //         // Bypass the fifo 
  //         outputs_delayed_i = outputs_fifo [7];
  //       end
  //     end

  //   // Move the FIFO. Fifo[i] becomes fifo [i+1]. Fifo[7] always takes the fresh input
  //   assign outputs_fifo [7] = outputs_i;
  //   for (genvar i = 0; i < 7; i++) begin : g_instr_req_int_fifo
  //     always_ff @(posedge clk_i or negedge rst_ni) begin
  //       if(!rst_ni) begin
  //         outputs_fifo[i] <= 'b0;
  //       end else begin
  //           outputs_fifo[i] <= outputs_fifo[i+1];
  //       end
  //     end
  //   end
  //   // --- Assess output mismatch --- //
  //   // Combinational logic for the outputs mismatch.
  //   // As soon as, either the core or the external core's outputs change,
  //   // the output mismatch line is evaluated.

  //   logic outputs_mismatch;
  //   assign outputs_mismatch = (ext_outputs_i != outputs_delayed_i);
    
    
  //   // --- Trigger a core rollback --- //
  //   //
  //   // A core rollback can only be triggered if rb_en of the csr_lockstep_i is asserted.
  //   // To trigger a core rollback, the core's mode must also be accounted for :
  //   //
  //   // -> Split :
  //   // trigger only a rb if any of the external rollback triggers are asserted.
  //   //
  //   // -> Main :
  //   // trigger a rb if outputs mismatch and the mismatch counter is below the csr_lockstep.mismatch_cnt.
  //   // trigger a rb if any of the external rollback triggers are asserted.
  //   //
  //   // -> Shadow :
  //   // trigger only a rb if any of the external rollback triggers are asserted.

  //   always_ff @(posedge clk_i or negedge rst_ni) begin
  //       if(!rst_ni) begin
  //         core_rb_trig_o <= 1'b0;
  //         end
  //       else begin
  //         if(csr_lockstep_i.rb_en == 1'b1) begin
  //           if(|ext_rb_trig_i == 1'b1) begin
  //             core_rb_trig_o <= 1'b1;
  //           end else if(csr_lockstep_i.core_mode == 2'b01) begin
  //             if(mismatch_counter_local < csr_lockstep_i.mismatch_cnt) begin
  //               if(outputs_mismatch == 1'b1) begin
  //                 core_rb_trig_o <= 1'b1;

  //               end else begin 
  //                 core_rb_trig_o <= 1'b0;
  //               end
  //             end else begin
  //               // don't rollback, rather trigger the alarms
  //               core_rb_trig_o <= 1'b0;
  //             end
  //           end else begin
  //             core_rb_trig_o <= 1'b0;
  //           end
  //         end
  //       end
  //     end
    
  //   // --- Output mismatch counter value --- //
  //   // If there are output mismatches, the mismatch counter value is outputted.
  //   // This is helpful for tracing errors and almost necessary for ASIL-D safety goals.
  //   assign mismatch_cnt_o = outputs_mismatch ? mismatch_counter_local : 'b0;
    

  //   // --- Update mismatch counter --- //
  //   // The mismatch counter is active only if the core mode is main.
  //   // It synchronizes the counting of how many mismatches there are for a given instruction.
  //   logic [MismatchCounterLen-1:0] mismatch_counter_local;

  //   always_ff @(posedge clk_i or negedge rst_ni) begin
  //       if(!rst_ni) begin
  //          mismatch_counter_local <= 0;
  //         end
  //       else begin
  //         if(csr_lockstep_i.core_mode == 2'b01) begin
  //           if(outputs_mismatch == 1'b1 & mismatch_counter_local < csr_lockstep_i.mismatch_cnt) begin
  //             mismatch_counter_local <= mismatch_counter_local + 1;
  //           end else begin
  //             mismatch_counter_local <= mismatch_counter_local;
  //           end
  //         end else begin
  //           mismatch_counter_local <= 'b0;
  //         end
  //       end
  //   end
  

endmodule
