# zephyr-extra

Out-of-tree Zephyr board support, kept in its own repository so it is versioned
independently of the Zephyr tree. Nothing here modifies `zephyr/`.

Currently one board: the **MYiR MYS-8MMX V2.0**.

---

## MYiR MYS-8MMX V2.0

![MYS-8MMX V2.0, top](boards/myir/mys_imx8mm_v20/doc/img/mys_imx8mm_v20.webp)

An NXP **i.MX8M Mini** single-board computer: four Cortex-A53 cores plus one
Cortex-M4, 2 GB DDR4, eMMC, microSD, gigabit Ethernet, WiFi/BT, HDMI and LVDS
output, USB host and Type-C, MIPI CSI, and an M.2 slot on the underside.

![MYS-8MMX V2.0, bottom](boards/myir/mys_imx8mm_v20/doc/img/mys_imx8mm_v20_bottom.webp)

Manufacturer: [MYIR Electronics](https://en.myir.cn/) — board photos above are
theirs.

This port covers the CPU cores, console, GPIO, watchdog and the A53↔M4 Message
Unit. Ethernet, storage, I²C, USB, PCIe and display are deliberately not
described yet — see the board doc for the full list.

### Build targets

Four targets, spanning both core types and three A53 core counts:

| Target | Cores | Purpose |
|---|---|---|
| `mys_imx8mm_v20/mimx8mm6/a53` | A53 core 0 | Single core. First bring-up target. |
| `mys_imx8mm_v20/mimx8mm6/a53/smp2` | A53 cores 2–3 | 2-core SMP, leaving cores 0–1 for Linux. |
| `mys_imx8mm_v20/mimx8mm6/a53/smp4` | A53 cores 0–3 | 4-core SMP, Zephyr owns the cluster. |
| `mys_imx8mm_v20/mimx8mm6/m4` | Cortex-M4 | TCM-resident AMP. |

The two SMP variants exist as separate board variants rather than one Kconfig
switch, because Zephyr derives the CPU count from the devicetree and
cross-checks it against `CONFIG_MP_MAX_NUM_CPUS` at runtime — a count cannot be
changed by Kconfig alone.

### Design notes

Board facts come from the board's **standalone** Linux DTS
(`mys-imx8mm-v20.dts`), which includes only `imx8mm.dtsi` and therefore
describes this hardware without the reference-board peripherals it does not
have. This port follows the same principle: derive from the SoC layer, not from
a vendor reference board.

Two things worth knowing up front:

- **The A-side Message Unit is declared by this port.** Zephyr's
  `nxp_mimx8mm_a53.dtsi` omits the MU entirely; only the M4 dtsi has one (the B
  side at `0x30ab0000`). MU_A at `0x30aa0000` is added in the board dtsi.
- **The M4 firmware is designed to be identical under Linux or Zephyr.** It is
  always the RPMsg *remote*, carrying a resource table so Linux `remoteproc` can
  load it, and its shared-memory window is deliberately the one the Linux DTS
  already reserves (`rpmsg@b8000000`, 4 MB).

---

## Using it

```bash
export ZEPHYR_EXTRA_MODULES=$(pwd)
cd ~/zephyrproject && source .venv/bin/activate
west build -p always -b mys_imx8mm_v20/mimx8mm6/a53 zephyr/samples/hello_world
```

`zephyr/module.yml` declares this repo as a Zephyr module with
`board_root: .`, so no `BOARD_ROOT` flag is needed. Alternatives: add the repo
to the workspace `west.yml` under `projects:`, or pass
`-DBOARD_ROOT=/path/to/zephyr-extra` per build.

Verify discovery with `west boards | grep mys`.

### Console

UART2 at 115200 on the **UART Debug** header (labelled on the top view above).
It is **3-wire only** — RXD/TXD, no RTS/CTS/DTR — so never enable hardware flow
control. This is `ttymxc1` under Linux.

### Loading

Zephyr images are not flashed; U-Boot loads them into RAM. A53 targets via
`go`, the M4 via `bootaux` (load the **ELF**, not the binary — `bootaux`
translates the ELF program headers). To run both cores, start the M4 first,
because `go` never returns.

Full command sequences are in
[`boards/myir/mys_imx8mm_v20/doc/index.rst`](boards/myir/mys_imx8mm_v20/doc/index.rst).

### Boot mode

Set by the **Boot Select** switches (SW1/SW2, bottom edge of the top view).
Transcribed from MYiR's Table 4-1; `X` = don't care:

| Boot mode | SW1 (1/2/3/4) | SW2 (5/6/7/8) |
|---|---|---|
| TF card (microSD) | OFF / ON / OFF / ON | OFF / ON / OFF / ON |
| eMMC | OFF / ON / ON / OFF | ON / OFF / ON / OFF |
| QSPI | OFF / ON / OFF / OFF | OFF / OFF / OFF / ON |
| USB download | ON / OFF / X / X | X / X / X / X |

---

## Status

**Build-verified only — nothing has been run on hardware.** All four targets
configure and link, `blinky` and `button` build against the board's `led0` /
`sw0` aliases, and the OpenAMP resource-table sample builds for the M4.

Load addresses (`0x50000000` for A53, `0x48000000` as the `bootaux` staging
buffer) are **unconfirmed** against `bdinfo`, and whether BL31 provides the PSCI
services that SMP needs is untested. See the board doc's "Known gaps" section,
and the scope and implementation report under `~/me/tech-docs/zephyr/`.

## Layout

```
boards/myir/mys_imx8mm_v20/     board definition (+ doc/, doc/img/)
zephyr/module.yml               declares this repo as a Zephyr module
```
