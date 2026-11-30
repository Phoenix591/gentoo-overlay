#!/bin/bash
KVER="${1}"
KIMG="${2}"
cp ${KIMG} /mnt/c/wsl-kernel.new
cp /usr/share/${KVER}/modules.vhdx /mnt/c/modules.vhdx.new
