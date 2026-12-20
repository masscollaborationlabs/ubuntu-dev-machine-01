# Learning GNU Assembler (GAS) on Debian / Kali Linux for Cybersecurity

**Start by setting up a native GNU toolchain (`binutils`, `gcc`, `gdb`) on Kali Linux and mastering x86_64 GNU Assembler (GAS) using Intel syntax (`.intel_syntax noprefix`) through hands-on binary inspection and syscall shellcoding.** Because the focus is cybersecurity on Debian/Kali, skipping abstract textbook simulators and working directly against the Linux kernel ABI and ELF binaries builds the exact muscle memory needed for reverse engineering and exploit development.

---

## 1. Set Up a Minimal, Native Toolchain

Everything needed is in the standard Debian/Kali repositories. Avoid bloated IDEs and stick to the core GNU tools so you learn how source code becomes an executable ELF binary:

```bash
sudo apt update && sudo apt install -y build-essential binutils gdb strace ltrace nasm python3-pwntools
```

* **`as` & `ld` (from `binutils`)**: The GNU Assembler and GNU Linker.
* **`objdump` & `readelf`**: Essential for inspecting the machine code bytes (`opcodes`) and ELF headers your assembly produces.
* **`gdb` (with `pwndbg` or `GEF`)**: Standard GDB is clunky for exploit development; installing GEF (GDB Enhanced Features) or `pwndbg` gives you an immediate view of registers, the stack, and disassembly on every step.

---

## 2. Master GAS Syntax and the System V AMD64 ABI

GAS defaults to AT&T syntax (`movq %rax, %rbx`), which puts the source first and prefixes registers with `%`. However, almost all cybersecurity tools—including `objdump -d -M intel`, Ghidra, Radare2, and x86_64 exploit writeups—use **Intel syntax**.

Always add `.intel_syntax noprefix` at the top of your `.s` files so your GAS code matches the disassembly you read in security tools:

```gas
.intel_syntax noprefix
.global _start

.section .text
_start:
    # write(1, msg, 14)
    mov rax, 1           # syscall number for sys_write
    mov rdi, 1           # file descriptor 1 (stdout)
    lea rsi, [rip + msg] # RIP-relative address of string
    mov rdx, 14          # length of string
    syscall

    # exit(0)
    mov rax, 60          # syscall number for sys_exit
    xor rdi, rdi         # exit code 0 (avoids null bytes)
    syscall

.section .rodata
msg:
    .ascii "Hello, Kali!\n"
```

Assemble and link it without the C runtime (`nostdlib`) to see pure kernel interaction:

```bash
as -o hello.o hello.s
ld -o hello hello.o
./hello
```

---

## 3. Follow a Security-Focused Learning Progression

Instead of writing generic math algorithms, structure your practice around how vulnerabilities and payloads actually work on Linux:

| Phase | Core Focus | Practical Cybersecurity Milestone |
| :--- | :--- | :--- |
| **1. Registers & Syscalls** | General-purpose registers (`RAX`–`R15`), `RIP`, `RSP`, `RBP`, `RFLAGS`, and direct Linux syscalls (`/usr/include/asm/unistd_64.h`). | Write standalone GAS programs that read/write files and spawn `/bin/sh` via `execve` (syscall `59`). |
| **2. C-to-Assembly Mapping** | Compile small C programs with `gcc -S -masm=intel -O0` and compare the `.s` output to the C source. | Recognize stack frames, function prologues/epilogues, loops, and `switch` jump tables in disassembled binaries. |
| **3. Calling Conventions** | The **System V AMD64 ABI**: first 6 integer/pointer arguments go in `RDI`, `RSI`, `RDX`, `RCX`, `R8`, `R9`, with return values in `RAX`. | Call `libc` functions (`printf`, `system`) from GAS, and write custom GAS functions called by a C harness. |
| **4. Shellcode Engineering** | Position-independent code (PIC) using `RIP`-relative addressing (`[rip + label]`) and eliminating null bytes (`\x00`). | Extract raw machine code with `objcopy -O binary` and execute it inside a C memory-mapped (`mmap`) buffer. |
| **5. Vulnerability Mechanics** | Stack buffer overflows, return-oriented programming (ROP) gadgets, and heap metadata corruption. | Smash a stack buffer in a vulnerable C binary (compiled with `-fno-stack-protector -z execstack`) and redirect `RIP` to your GAS shellcode. |

---

## 4. Daily Habits That Accelerate Retention

* **Inspect every binary you assemble**: Run `objdump -d -M intel hello` after every build. Seeing how `xor rdi, rdi` compiles to `48 31 ff` (3 bytes, zero nulls) while `mov rdi, 0` compiles to `48 c7 c7 00 00 00 00` (7 bytes, four nulls) teaches you why exploit developers write assembly the way they do.
* **Practice with wargames locally**: Use platforms like **pwn.college** (specifically their *Assembly Crash Course* and *Shellcode Injection* modules) or **OverTheWire Narnia/Behemoth** to apply GAS skills against real Linux ELF challenges.
* **Branch out to ARM64 (`aarch64`) later**: Once x86_64 GAS clicks, use `gcc-aarch64-linux-gnu` and `qemu-user` on Kali to practice ARM64 GAS—the same GNU workflow applies directly to mobile and embedded security.
