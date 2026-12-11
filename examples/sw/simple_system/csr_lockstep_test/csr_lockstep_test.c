// Copyright lowRISC contributors.
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

#include "simple_system_common.h"

/**
 * Write into CSR lockstep
 */
int main(int argc, char **argv) {
  
  // Set core to slave mode
  // Set lockstep delay to 0b111
  asm("li t0, 0xE");
  asm("csrw 0x800,t0");
  
  // Read reg
  asm("csrr t1,0x800");

  return 0;
}
