# CPU-with-HazardHandling

ECE4375 Final Project: 4-Stage Pipelined CPU

Safwan Kamal

## Datapath

![Datapath](datapath.svg)

## Overview
I built a 4-Stage pipelines CPU with structural, control and data hazard mitigations. We are not using a traditional 32-bit RISC-V architecture, though it is close. This is because we have used a set of assembly commands that compile to 49-bit machine instructions (assembler provided by the course instructor). The files have been thoroughly commented, and they still need cleanup. Check file comments for why some decisions were taken.

Benchmarks might be done later on. 
## Files

## Running the Testbench

```
iverilog -o build/tb.out tb.v
vvp build/tb.out
```
