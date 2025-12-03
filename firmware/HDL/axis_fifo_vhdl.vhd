
library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_misc.all;

library xpm;
use xpm.vcomponents.all;

entity axis_fifo_vhdl is
  generic (
    C_S_AXIS_TDATA_WIDTH : integer range 8 to 128   := 32;
    C_M_AXIS_TDATA_WIDTH : integer range 8 to 128   := 32;
    C_FIFO_DEPTH         : integer range 16 to 4096 := 64
  );
  port (
    AXIS_ACLK     : in std_logic;
    AXIS_ARESETN  : in std_logic;
    S_AXIS_TVALID : in std_logic;
    S_AXIS_TREADY : out std_logic;
    S_AXIS_TDATA  : in std_logic_vector(C_S_AXIS_TDATA_WIDTH - 1 downto 0);
    M_AXIS_TVALID : out std_logic;
    M_AXIS_TREADY : in std_logic;
    M_AXIS_TDATA  : out std_logic_vector(C_M_AXIS_TDATA_WIDTH - 1 downto 0)
  );
end entity axis_fifo_vhdl;

architecture synth_rtl of axis_fifo_vhdl is
  subtype cntrl_range is integer range 1 downto 0;
  signal fifo_reset : std_logic;

  signal fifo_rd_cntrl : std_logic_vector(cntrl_range);
  signal fifo_wr_cntrl : std_logic_vector(cntrl_range);

  alias fifo_empty       : std_logic is fifo_rd_cntrl(0);
  alias fifo_rd_rst_busy : std_logic is fifo_rd_cntrl(1);
  alias fifo_full        : std_logic is fifo_wr_cntrl(0);
  alias fifo_wr_rst_busy : std_logic is fifo_wr_cntrl(1);

  signal fifo_wr_en : std_logic;
  signal fifo_rd_en : std_logic;

  signal axis_tready : std_logic;
  signal axis_tvalid : std_logic;

  signal axis_tvalid_delay : std_logic;

  signal fifo_dout : std_logic_vector(C_M_AXIS_TDATA_WIDTH - 1 downto 0);
begin
  fifo_reset <= not AXIS_ARESETN;

  M_AXIS_TDATA <= fifo_dout;
  axis_tvalid  <= nor_reduce(fifo_rd_cntrl);
  axis_tready  <= nor_reduce(fifo_wr_cntrl);

  S_AXIS_TREADY <= axis_tready;
  M_AXIS_TVALID <= axis_tvalid;

  fifo_wr_en <= S_AXIS_TVALID and axis_tready;

  process (AXIS_ACLK) is
  begin
    if (rising_edge(AXIS_ACLK)) then
      if (AXIS_ARESETN = '0') then
        fifo_rd_en <= '0';
        axis_tvalid_delay <= '0';
      else
        fifo_rd_en <= axis_tvalid and not axis_tvalid_delay;
        axis_tvalid_delay <= axis_tvalid and not M_AXIS_TREADY;
      end if;
    end if;
  end process;

  xmp_fifo_sync_inst : xpm_fifo_sync
  generic map(
    FIFO_MEMORY_TYPE  => "block",
    ECC_MODE          => "no_ecc",
    FIFO_WRITE_DEPTH  => C_FIFO_DEPTH,
    WRITE_DATA_WIDTH  => C_S_AXIS_TDATA_WIDTH,
    READ_DATA_WIDTH   => C_M_AXIS_TDATA_WIDTH,
    READ_MODE         => "std",
    FIFO_READ_LATENCY => 1
  )
  port map(
    rst           => fifo_reset,
    wr_clk        => AXIS_ACLK,
    wr_en         => fifo_wr_en,
    din           => S_AXIS_TDATA,
    full          => fifo_full,
    rd_en         => fifo_rd_en,
    dout          => fifo_dout,
    empty         => fifo_empty,
    wr_rst_busy   => fifo_wr_rst_busy,
    rd_rst_busy   => fifo_rd_rst_busy,
    sleep         => '0',
    injectdbiterr => '0',
    injectsbiterr => '0'
  );

end architecture synth_rtl;