# Python Fundamentals: Integrating Custom GNU Assembler, C, and C++ Libraries Without Virtual Environments or Third-Party Frameworks

To use Python without virtual environments or third-party tools, you can compile your GNU Assembler (GAS), C, and C++ code into standard **shared libraries (`.so` on GNU/Linux)** and load them via Python’s built-in **`ctypes` module**, or compile them directly as **native Python C-API extension modules** using only the system `gcc`/`g++` toolchain and Python's standard library.

Both approaches bypass `pip`, `venv`, `setuptools`, and external bindings (like pybind11 or Cython) while keeping a clean boundary between your low-level systems code and Python's runtime.

---

## Architecture Overview: Bridging GAS, C, and C++ to Python

Python's C runtime expects a predictable **C Application Binary Interface (ABI)** (such as the System V AMD64 ABI on x86_64 Linux). Because C++ mangles symbol names and GAS operates directly on raw registers and stack frames, the cleanest pattern is a three-layer architecture:

1. **GNU Assembler (`.s`)**: Implements hot loops, SIMD intrinsics, or direct syscalls adhering strictly to the platform's C calling convention (`rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9` for arguments; `rax` for return values on x86_64).
2. **C++ Core (`.cpp`)**: Handles object lifecycles, templates, memory pools, and complex data structures.
3. **Pure C ABI Shim (`extern "C"`)**: Exposes flat C functions and opaque pointers (`void*`) that hide C++ classes and wrap your GAS routines. Python talks exclusively to this C layer.

---

## Method 1: Zero-Dependency Shared Library + Built-in `ctypes` (Recommended)

This is the cleanest approach if you want your GAS/C/C++ libraries to remain **completely independent of Python**. The resulting `.so` binary works identically in Python, GNU Guile Scheme, C, or any other language with a Foreign Function Interface (FFI).

### 1. GNU Assembler Routine (`math_fast.s`)
Write an x86_64 System V ABI function that adds two 64-bit integers and scales the result:

```gas
.intel_syntax noprefix
.text
.globl asm_fused_add_scale
.type asm_fused_add_scale, @function

# int64_t asm_fused_add_scale(int64_t a, int64_t b, int64_t scale)
# rdi = a, rsi = b, rdx = scale
asm_fused_add_scale:
    mov rax, rdi
    add rax, rsi
    imul rax, rdx
    ret
```

### 2. C++ Engine & `extern "C"` ABI Wrapper (`engine.cpp`)
Wrap your C++ state and GAS function in a flat C interface:

```cpp
#include <cstdint>
#include <vector>

// Declare the GAS symbol with C linkage
extern "C" int64_t asm_fused_add_scale(int64_t a, int64_t b, int64_t scale);

class CustomEngine {
public:
    explicit CustomEngine(int64_t factor) : scale_factor(factor) {}
    int64_t compute(int64_t a, int64_t b) const {
        return asm_fused_add_scale(a, b, scale_factor);
    }
private:
    int64_t scale_factor;
};

// Pure C ABI exported to Python
extern "C" {
    void* engine_create(int64_t factor) {
        return new CustomEngine(factor);
    }

    int64_t engine_compute(void* handle, int64_t a, int64_t b) {
        auto* eng = static_cast<CustomEngine*>(handle);
        return eng->compute(a, b);
    }

    void engine_destroy(void* handle) {
        delete static_cast<CustomEngine*>(handle);
    }
}
```

### 3. Compile Directly with GCC/G++
Compile everything as Position-Independent Code (`-fPIC`) into a shared object without any external build tools:

```bash
gcc -c -fPIC math_fast.s -o math_fast.o
g++ -O3 -std=c++20 -fPIC -shared engine.cpp math_fast.o -o libmyframework.so
```

### 4. Load and Run in Standard Python (`main.py`)
Use Python's built-in `ctypes` library—no virtual environment or `pip` required:

```python
import ctypes
import os

# Load the shared library directly from your project directory
lib_path = os.path.abspath("./libmyframework.so")
lib = ctypes.CDLL(lib_path)

# Define exact C function signatures for type safety
lib.engine_create.argtypes = [ctypes.c_int64]
lib.engine_create.restype = ctypes.c_void_p

lib.engine_compute.argtypes = [ctypes.c_void_p, ctypes.c_int64, ctypes.c_int64]
lib.engine_compute.restype = ctypes.c_int64

lib.engine_destroy.argtypes = [ctypes.c_void_p]
lib.engine_destroy.restype = None

# Use your framework in Python
handle = lib.engine_create(10)
try:
    result = lib.engine_compute(handle, 15, 27)
    print(f"Computed via GAS + C++: {result}")  # Outputs 420
finally:
    lib.engine_destroy(handle)
```

---

## Method 2: Native Python C-API Extension Module (`<Python.h>`)

If you want `import myframework` to work natively in Python without writing `ctypes` wrappers—and you want direct access to Python buffers, lists, or zero-copy `memoryview` objects—compile against your system's `python3-dev` headers directly with `g++`.

### 1. C++ Extension Module (`py_bridge.cpp`)

```cpp
#define PY_SSIZE_T_CLEAN
#include <Python.h>
#include <cstdint>

extern "C" int64_t asm_fused_add_scale(int64_t a, int64_t b, int64_t scale);

static PyObject* py_compute(PyObject* self, PyObject* args) {
    long long a, b, scale;
    if (!PyArg_ParseTuple(args, "LLL", &a, &b, &scale)) {
        return nullptr;
    }
    int64_t res = asm_fused_add_scale(a, b, scale);
    return PyLong_FromLongLong(res);
}

static PyMethodDef FrameworkMethods[] = {
    {"compute", py_compute, METH_VARARGS, "Run GAS + C++ calculation."},
    {nullptr, nullptr, 0, nullptr}
};

static struct PyModuleDef framework_module = {
    PyModuleDef_HEAD_INIT,
    "myframework",
    nullptr,
    -1,
    FrameworkMethods
};

PyMODINIT_FUNC PyInit_myframework(void) {
    return PyModule_Create(&framework_module);
}
```

### 2. Compile Using System `python3-config`
Query the system Python include paths directly and output a `.so` file matching Python's extension suffix:

```bash
g++ -O3 -std=c++20 -fPIC -shared \
    $(python3-config --includes) \
    py_bridge.cpp math_fast.o \
    -o myframework$(python3-config --extension-suffix)
```

### 3. Import Directly in Python

```python
import myframework

print(myframework.compute(15, 27, 10))  # Outputs 420
```

---

## Comparison of Approaches

| Feature | `ctypes` + Pure C ABI (`.so`) | Native Python C-API (`<Python.h>`) |
| :--- | :--- | :--- |
| **External Dependencies** | None (built into standard Python) | None (requires only system `python3-dev` headers) |
| **Library Reusability** | High (same `.so` works in C, C++, Guile, Lua, etc.) | Low (compiled binary is tied to Python's C API) |
| **Call Overhead** | Slight FFI marshaling overhead per call | Lowest possible overhead; native `PyObject*` access |
| **Zero-Copy Data Sharing** | Pass raw pointers via `ctypes.addressof()` / `byref()` | Native `Py_buffer` protocol (`memoryview`) |
| **Best Use Case** | Core system frameworks meant to outlive Python | Tight Python scripting glue and high-frequency calls |

---

## Organizing Your Own Pure-Python Framework Without `venv` or `pip`

To structure your Python wrapper classes and custom framework modules cleanly on your system without touching `/usr/lib` or creating virtual environments:

* **Use `PYTHONPATH` or `.pth` files**: Keep your custom framework in a dedicated directory (e.g., `~/frameworks/myframework/`) containing both your compiled `.so` binaries and pure-Python package files (`__init__.py`). Export `PYTHONPATH="$HOME/frameworks:$PYTHONPATH"` in your shell profile so any script can `import myframework` system-wide.
* **Isolate System Python**: Run scripts with `python3 -I` (isolated mode) or `python3 -S` when testing to ensure no accidental user-site packages interfere with your own libraries.
* **Automate Builds with `make` or `CMake`**: Use a single `Makefile` to assemble `.s` files with `as`/`gcc`, compile `.cpp` files with `g++`, and drop the resulting `.so` directly into your Python package folder.
