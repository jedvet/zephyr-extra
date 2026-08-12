# Copyright 2026 Vitaliy Panchenko
# SPDX-License-Identifier: Apache-2.0

# The A53 targets are loaded from U-Boot ("go"); the M4 via "bootaux".
# No automated flash runner is wired up — see doc/index.rst for the
# U-Boot command sequences.

if(CONFIG_BOARD_MYS_IMX8MM_V20_MIMX8MM6_M4)
  board_set_debugger_ifnset(jlink)
  board_runner_args(jlink "--device=MIMX8MM6_M4")
  include(${ZEPHYR_BASE}/boards/common/jlink.board.cmake)
endif()

if(CONFIG_SOC_MIMX8MM6_A53)
  board_set_debugger_ifnset(jlink)
  board_runner_args(jlink "--device=MIMX8MM6_A53_0" "--no-reset" "--flash-sram")
  include(${ZEPHYR_BASE}/boards/common/jlink.board.cmake)
endif()
