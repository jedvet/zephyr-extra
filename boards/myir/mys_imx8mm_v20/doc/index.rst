.. zephyr:board:: mys_imx8mm_v20

MYiR MYS-8MMX V2.0
##################

Overview
********

The MYiR MYS-8MMX V2.0 is an NXP i.MX8M Mini single-board computer with 2 GB
DDR4, four Cortex-A53 cores and one Cortex-M4, from `MYIR Electronics`_.

Alongside the CPU cores it carries eMMC, microSD, gigabit Ethernet (Motorcomm
YT8521 PHY), WiFi/BT, HDMI and LVDS output, USB host and Type-C, MIPI CSI, and
an M.2 slot on the underside.

.. figure:: img/mys_imx8mm_v20_bottom.webp
   :align: center
   :alt: MYS-8MMX V2.0, bottom view

   Underside: QSPI flash and the M.2 SSD slot.

.. _MYIR Electronics: https://en.myir.cn/

Supported build targets
***********************

.. list-table::
   :header-rows: 1

   * - Target
     - Core(s)
     - Notes
   * - ``mys_imx8mm_v20/mimx8mm6/a53``
     - A53 core 0
     - Single core. First bring-up target.
   * - ``mys_imx8mm_v20/mimx8mm6/a53/smp2``
     - A53 cores 2-3
     - 2-core SMP, leaves cores 0-1 for Linux.
   * - ``mys_imx8mm_v20/mimx8mm6/a53/smp4``
     - A53 cores 0-3
     - 4-core SMP, Zephyr owns the cluster.
   * - ``mys_imx8mm_v20/mimx8mm6/m4``
     - Cortex-M4
     - TCM-resident, AMP.

Hardware
********

- Console: UART2 (``ttymxc1`` under Linux) at 115200, on the J16 debug header.
  **3-wire only** - RXD/TXD, no RTS/CTS/DTR, so never enable hardware flow
  control.
- LEDs: ``led0`` = "cpu" on GPIO3_IO16, ``led1`` = "user" on GPIO5_IO4. Both
  active low.
- Button: ``sw0`` = "user" on GPIO3_IO19, active low with pull-up.
- Watchdog: ``wdog1``.
- MU (Message Unit): ``mu_a`` at 0x30aa0000 on the A53 side, ``mailbox0`` at
  0x30ab0000 on the M4 side. Disabled by default on A53; enable per application.

Building
********

The board lives outside the Zephyr tree. Point Zephyr at this repository:

.. code-block:: console

   export ZEPHYR_EXTRA_MODULES=/path/to/zephyr-extra
   west build -p always -b mys_imx8mm_v20/mimx8mm6/a53 samples/hello_world

Alternatively add the repository to the workspace manifest, or pass
``-DBOARD_ROOT=/path/to/zephyr-extra``.

Boot mode
*********

Set with the **Boot Select** DIP switches (SW1/SW2). Transcribed from MYiR's
Table 4-1; ``X`` means don't care:

.. list-table::
   :header-rows: 1

   * - Boot mode
     - SW1 (1/2/3/4)
     - SW2 (5/6/7/8)
   * - TF card (microSD)
     - OFF / ON / OFF / ON
     - OFF / ON / OFF / ON
   * - eMMC
     - OFF / ON / ON / OFF
     - ON / OFF / ON / OFF
   * - QSPI
     - OFF / ON / OFF / OFF
     - OFF / OFF / OFF / ON
   * - USB download
     - ON / OFF / X / X
     - X / X / X / X

Running from U-Boot
*******************

Neither A53 nor M4 images are flashed; U-Boot loads them into RAM.

Determine the SD/eMMC device numbering first - it is board specific:

.. code-block:: console

   mmc list
   part list mmc <n>

A53 targets
===========

The load address must match the ``dram`` node in
:file:`mys_imx8mm_v20_a53_common.dtsi` (currently ``0x50000000``), because
``CONFIG_XIP=n`` and ``CONFIG_KERNEL_DIRECT_MAP=y`` mean the image runs in
place. A mismatch hangs silently.

.. code-block:: console

   fatload mmc <dev>:<part> 0x50000000 zephyr.bin
   dcache off; icache flush; go 0x50000000

Confirm the address is clear of U-Boot, BL31 and any DTB/initrd load addresses
with ``bdinfo`` before trusting it.

M4 target
=========

Load the **ELF**, not the binary. ``bootaux`` translates the ELF program
headers, mapping the M4-view TCML address ``0x1ffe0000`` to the A-core view
``0x007e0000`` automatically, and reads SP/PC from the vector table:

.. code-block:: console

   fatload mmc <dev>:<part> 0x48000000 zephyr.elf
   bootaux 0x48000000

``0x48000000`` is only a staging buffer - ``bootaux`` copies from there into
TCM.

Both cores together
===================

Start the M4 **first**: ``go`` never returns, so any ``bootaux`` must precede
it.

.. code-block:: console

   fatload mmc <dev>:<part> 0x48000000 zephyr_m4.elf
   bootaux 0x48000000
   fatload mmc <dev>:<part> 0x50000000 zephyr_a53.bin
   dcache off; icache flush; go 0x50000000

Both images default to UART2. For concurrent operation one of them must give up
the console - move the M4 to ``uart4`` (pinctrl group is already defined, but
whether the pads are broken out on this board is unverified) or build it with
``CONFIG_UART_CONSOLE=n``.

SMP
***

Secondary A53 cores are started through PSCI ``CPU_ON``, which is serviced by
ARM Trusted Firmware (BL31) at EL3 - not by Zephyr. The standard i.MX8M boot
chain (SPL -> BL31 -> U-Boot) leaves BL31 resident.

``CONFIG_MP_MAX_NUM_CPUS`` must equal the number of ``status = "okay"`` CPU
nodes in the devicetree; :file:`arch/arm64/core/smp.c` asserts this, but the
assert is compiled out unless ``CONFIG_ASSERT=y``. Enable it during bring-up,
otherwise a mismatch produces a silent hang instead of a message.

``CONFIG_ARM64_FALLBACK_ON_RESERVED_CORES=y`` is useful while establishing PSCI
behaviour: it downgrades a failed core start from a panic to a skip.

Inter-processor communication
*****************************

The M4 firmware is intended to be **identical** whether the A cores run Linux
or Zephyr. It is always the RPMsg *remote*; only the host differs:

- **Linux** parses the ``.resource_table`` section of the M4 ELF and maps the
  vrings it declares.
- **A Zephyr A-side** does not read a resource table - it uses statically
  configured addresses from ``zephyr,ipc_shm``.

So the shared-memory window must agree on both sides. The M4 target declares:

.. code-block:: devicetree

   shram: memory@b8000000 {
           compatible = "mmio-sram";
           reg = <0xb8000000 DT_SIZE_M(4)>;
   };

which is deliberately the window the board's Linux DTS already reserves as
``rpmsg@b8000000``.

Applications doing RPMsg with a Linux A-side must add:

.. code-block:: cfg

   CONFIG_IPM_IMX_MAX_DATA_SIZE_4=y

The i.MX IPM driver otherwise defaults to 16-byte messages with a single
message id; Linux's ``imx-mu`` expects the 4-byte / four-id layout. This cannot
be defaulted from the board because the upstream Kconfig choice is anonymous.

To use the MU from an A53 application, enable it in an overlay:

.. code-block:: devicetree

   &mu_a {
           status = "okay";
   };

Known gaps
**********

- Nothing has been run on hardware yet - all targets are build-verified only.
- Load addresses (``0x50000000``, ``0x48000000``) are unconfirmed against
  ``bdinfo``.
- Ethernet, SD/eMMC, I2C, PCIe, USB, WiFi/BT and the LT8912B display bridge are
  not described.
- Linux side needs an ``imx8mm-cm4`` remoteproc node added before the
  Linux-to-M4 direction can be tested.
