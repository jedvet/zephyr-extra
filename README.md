# zephyr-extra

Out-of-tree Zephyr board support, kept in its own repository so it is versioned
independently of the Zephyr tree.

## Contents

```
boards/myir/mys_imx8mm_v20/     MYiR MYS-8MMX V2.0 (i.MX8M Mini, 4x A53 + M4)
zephyr/module.yml               declares this repo as a Zephyr module (board_root)
```

## Use

```bash
export ZEPHYR_EXTRA_MODULES=$(pwd)
cd ~/zephyrproject && source .venv/bin/activate
west build -p always -b mys_imx8mm_v20/mimx8mm6/a53 zephyr/samples/hello_world
```

Alternatives to `ZEPHYR_EXTRA_MODULES`: add this repo to the workspace
`west.yml` under `projects:`, or pass `-DBOARD_ROOT=/path/to/zephyr-extra` on
each build.

## Board targets

| Target | Cores |
|---|---|
| `mys_imx8mm_v20/mimx8mm6/a53` | A53 core 0 (single) |
| `mys_imx8mm_v20/mimx8mm6/a53/smp2` | A53 cores 2–3 (2-core SMP; 0–1 left for Linux) |
| `mys_imx8mm_v20/mimx8mm6/a53/smp4` | A53 cores 0–3 (4-core SMP) |
| `mys_imx8mm_v20/mimx8mm6/m4` | Cortex-M4 (AMP) |

See `boards/myir/mys_imx8mm_v20/doc/index.rst` for U-Boot load commands, SMP
notes, and the Linux/Zephyr RPMsg interop requirements.

## Status

Build-verified only — **nothing has been run on hardware**. Load addresses are
unconfirmed. See the "Known gaps" section of the board doc.
