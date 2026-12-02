// Copyright lowRISC contributors.
// Licensed under the Apache License, Version 2.0, see LICENSE for details.
// SPDX-License-Identifier: Apache-2.0

#include "simple_system_common.h"

/**
 * Write into CSR lockstep
 */
int main(int argc, char **argv) {
  
  // Load csr lockstep value to t0
  asm("li t0, 0xAAAA");

  // Write t0 to csr lockstep 
  asm("csrw 0x800,t0");
  asm("csrr t1,0x800");

  return 0;
}
