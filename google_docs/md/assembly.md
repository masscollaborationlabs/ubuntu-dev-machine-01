# Comparing Assembly Languages on GNU/Linux (Debian & Ubuntu)

I would choose **GNU Assembler (GAS)** for systems integration and multi-architecture support on Debian and Ubuntu, or **NASM** if you are writing standalone x86/x86_64 code and want clean Intel syntax without AT&T defaults.

On Debian-based systems, assembly "languages" actually refer to **assemblers** (which define the syntax, directives, and macro systems) targeting the underlying hardware instruction set architecture (ISA), such as x86_64 or ARM64 (AArch64).

## Quick Comparison of Major Assemblers on Debian/Ubuntu

| Assembler | Default Syntax | Supported Architectures | Macro System | Primary Use Case | Debian/Ubuntu Package |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **GNU Assembler (`as` / GAS)** | AT&T (Intel optional via `.intel_syntax`) | x86, x86_64, ARM, ARM64, RISC-V, MIPS, PowerPC, etc. | Basic (`.macro`), relies on C preprocessor (`gcc`) | Linux kernel, glibc, GCC compiler backend, cross-platform systems code | `binutils` |
| **NASM** (Netwide Assembler) | Intel | x86, x86_64 only | Very powerful, built-in multi-line macros | Standalone x86 assembly, bootloaders, SIMD/multimedia routines | `nasm` |
| **YASM** | Intel (also supports GAS/AT&T) | x86, x86_64 only | NASM-compatible | Legacy multimedia projects (largely superseded by NASM) | `yasm` |
| **FASM** (Flat Assembler) | Intel | x86, x86_64 (ARM via FASMARM) | Self-hosting, advanced compile-time macro engine | Tiny binaries, OS dev, zero-dependency single-pass builds | `fasm` |
| **LLVM Integrated Assembler (`llvm-mc`)** | AT&T or Intel | x86, ARM, ARM64, RISC-V, WebAssembly, etc. | GAS-compatible | Clang/Rust/Swift compiler ecosystems | `llvm` / `clang` |

---

## Detailed Breakdown & Trade-offs

### 1. GNU Assembler (GAS / `as`)
GAS is the default backend assembler for the GNU Compiler Collection (GCC) and comes pre-installed on almost every Debian/Ubuntu development setup via the `binutils` package.
* **Pros:** 
  * Supports virtually every CPU architecture Debian runs on (x86_64, AArch64, RISC-V, s390x, etc.).
  * Integrates seamlessly with C/C++ build systems (Make, CMake) and debuggers (`gdb`) when invoked through `gcc`.
  * Supports `.S` files (capital S), which automatically run through the C preprocessor so you can use `#include` and `#define`.
* **Cons:** 
  * Defaults to **AT&T syntax** (`movq %rax, %rbx`), which puts the source operand first, prefixes registers with `%`, and requires size suffixes (`b`, `w`, `l`, `q`).
  * You can switch to Intel syntax with `.intel_syntax noprefix`, though some edge-case directives still feel tailored to AT&T conventions.

### 2. NASM (Netwide Assembler)
NASM is the most popular standalone assembler for x86 and x86_64 Linux development.
* **Pros:**
  * Uses clean, readable **Intel syntax** (`mov rbx, rax`) where the destination comes first and memory addressing is intuitive (`[rax + rbx*4 + 8]`).
  * Features an exceptional macro preprocessor capable of generating complex repetitive structures, loops, and data tables at assemble time.
  * Completely independent of GCC's internal quirks.
* **Cons:**
  * **Strictly limited to x86 and x86_64.** If you need to port your code to ARM64 (e.g., Raspberry Pi or ARM servers), you must rewrite it using GAS or another ARM assembler.
  * Requires an extra build step (`nasm -f elf64`) before linking with `ld` or `gcc`.

### 3. FASM (Flat Assembler)
FASM is a fast, self-hosting assembler written in assembly itself.
* **Pros:**
  * Can output directly to an executable ELF binary without needing an external linker (`ld`), making it ideal for experimenting with tiny executables and raw Linux syscalls.
  * Its macro system acts almost like a functional programming language at compile time.
* **Cons:**
  * Primarily targets x86/x86_64 (ARM support exists via separate forks like FASMARM, which are not packaged in standard Debian repositories).
  * Smaller ecosystem and fewer modern C/C++ integration examples compared to GAS and NASM.

### 4. YASM
YASM was created as a modular rewrite of NASM to support x86_64 early on and accept both NASM and GAS syntax.
* **Pros:** Drop-in replacement for older NASM codebases; supports DWARF debugging formats well.
* **Cons:** Development has effectively stalled for years. NASM has long since caught up and surpassed YASM, making NASM the better choice for new projects.

### 5. LLVM Integrated Assembler (`clang` / `llvm-mc`)
If you compile C, C++, or Rust using Clang/LLVM on Debian or Ubuntu, LLVM uses its own built-in assembler rather than GNU `as`.
* **Pros:** Aims for 100% compatibility with GAS syntax while offering cleaner error messages and tight integration with LLVM's toolchain (`lld`, `lldb`).
* **Cons:** Mainly used as a compiler backend or for inline assembly rather than standalone assembly projects.

---

## Syntax Comparison (x86_64 Linux `exit(0)` Syscall)

To see how the two main syntax families look on Debian/Ubuntu:

**GAS (AT&T Syntax - `exit.s`)**
```gas
.global _start
.text
_start:
    movq $60, %rax      # syscall number 60 (sys_exit)
    xorq %rdi, %rdi     # status = 0
    syscall
```
*Build:* `as exit.s -o exit.o && ld exit.o -o exit`

**NASM (Intel Syntax - `exit.asm`)**
```nasm
global _start
section .text
_start:
    mov rax, 60         ; syscall number 60 (sys_exit)
    xor rdi, rdi        ; status = 0
    syscall
```
*Build:* `nasm -f elf64 exit.asm -o exit.o && ld exit.o -o exit`

---

## Which One Should You Pick?
* **Choose GAS** if you are writing inline assembly in C/C++, working on Linux kernel modules, linking tightly with `glibc`, or targeting multiple architectures like **x86_64 and ARM64**.
* **Choose NASM** if you are learning x86_64 assembly from scratch, building standalone x86_64 tools, or writing heavy SIMD (SSE/AVX) routines where Intel syntax is much easier to read and write.
* **Choose FASM** if you want to build zero-dependency, self-contained x86_64 ELF binaries without invoking a linker.
