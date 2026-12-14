//RTL Code off APB Slave
module apb_uart_slave (
    // AMBA APB3 Slave Interface (PCLK domain)
    input  wire        PCLK,
    input  wire        PRESETn,
    input  wire        PSEL,
    input  wire        PENABLE,
    input  wire        PWRITE,
    input  wire [7:0]  PADDR,
    input  wire [31:0] PWDATA,
    output reg  [31:0] PRDATA,
    output wire        PREADY,
    output reg         PSLVERR,

    // TX Async FIFO Interface (PCLK domain)
    output wire        tx_fifo_wr,
    output wire [7:0]  tx_fifo_wdata,
    input  wire        tx_fifo_full,

    // RX Async FIFO Interface (PCLK domain)
    output wire        rx_fifo_rd,
    input  wire [7:0]  rx_fifo_rdata,
    input  wire        rx_fifo_empty
);

    // Register Address Offsets
    localparam [7:0] ADDR_TX_DATA = 8'h00,
                     ADDR_RX_DATA = 8'h04,
                     ADDR_STATUS  = 8'h08;

    // APB3 Transfer Phases
    wire apb_setup  = PSEL && !PENABLE;
    wire apb_access = PSEL &&  PENABLE;

    // Zero-wait-state APB3 slave
    assign PREADY = 1'b1;

    // Single-cycle FIFO push/pop strobes during ACCESS phase
    assign tx_fifo_wdata = PWDATA[7:0];
    assign tx_fifo_wr    = apb_access &&  PWRITE && (PADDR == ADDR_TX_DATA) && !tx_fifo_full;
    assign rx_fifo_rd    = apb_access && !PWRITE && (PADDR == ADDR_RX_DATA) && !rx_fifo_empty;

    // Glitch-free registered PRDATA and PSLVERR (sampled at end of SETUP for ACCESS phase)
    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            PRDATA  <= 32'd0;
            PSLVERR <= 1'b0;
        end else if (apb_setup) begin
            PRDATA  <= 32'd0;
            PSLVERR <= 1'b0;

            if (PWRITE) begin
                case (PADDR)
                    ADDR_TX_DATA: PSLVERR <= tx_fifo_full; // Overflow protection
                    default:      PSLVERR <= 1'b1;         // Read-only or unmapped address
                endcase
            end else begin
                case (PADDR)
                    ADDR_RX_DATA: begin
                        PRDATA  <= {24'd0, rx_fifo_rdata};
                        PSLVERR <= rx_fifo_empty;          // Underflow protection
                    end
                    ADDR_STATUS: begin
                        PRDATA  <= {30'd0, rx_fifo_empty, tx_fifo_full};
                        PSLVERR <= 1'b0;
                    end
                    default: PSLVERR <= 1'b1;              // Write-only or unmapped address
                endcase
            end
        end else if (!PSEL) begin
            PRDATA  <= 32'd0;
            PSLVERR <= 1'b0;
        end
    end

endmodule
