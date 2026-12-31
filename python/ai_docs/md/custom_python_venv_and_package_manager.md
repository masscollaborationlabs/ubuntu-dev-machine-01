# Custom Python Virtual Environment and Package Manager Guide

You can replace `pip` and `venv` completely by using Python’s built-in **PEP 405 virtual environment mechanism** (`pyvenv.cfg` + symlinks) alongside a custom package manager that manipulates **`sys.path`** and **`.pth` files**. This allows you to integrate Python packages directly into your OS-level or project-level packaging workflow without relying on PyPI or `pip`.

---

## Part 1: Creating a Virtual Environment with Your Own Codebase (No `venv` or `virtualenv`)

When Python starts up, it checks the directory where the `python3` binary was invoked (and one level up) for a file named **`pyvenv.cfg`**. If it finds this file, Python automatically isolates itself from the system `site-packages` directory and points `sys.prefix` to your custom environment directory.

### 1. Directory Structure
Create the standard directory layout for your custom virtual environment (e.g., `./myenv`):

```text
myenv/
├── pyvenv.cfg
├── bin/
│   └── python3 -> /usr/bin/python3
└── lib/
    └── python3.X/          # Match your system Python version (e.g., python3.12)
        └── site-packages/
```

### 2. Shell Implementation to Build the Environment
You can generate this in a few lines of POSIX shell or C/Go/Rust:

```sh
#!/bin/sh
ENV_DIR="${1:-./myenv}"
SYS_PYTHON="$(command -v python3)"
PY_VER="$($SYS_PYTHON -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')"

mkdir -p "$ENV_DIR/bin" "$ENV_DIR/lib/python${PY_VER}/site-packages"
ln -s "$SYS_PYTHON" "$ENV_DIR/bin/python3"
ln -s "$SYS_PYTHON" "$ENV_DIR/bin/python"

cat <<EOF > "$ENV_DIR/pyvenv.cfg"
home = $(dirname "$SYS_PYTHON")
include-system-site-packages = false
version = $($SYS_PYTHON -c 'import sys; print(".".join(map(str, sys.version_info[:3])))')
EOF
```

* **`include-system-site-packages = false`**: Tells the CPython interpreter at startup (`Modules/getpath.py`) to ignore `/usr/lib/python3.X/site-packages` and only load packages from `$ENV_DIR/lib/python3.X/site-packages`.
* **Activation**: You do not even need an `activate` script—running `./myenv/bin/python3` automatically activates the isolated environment. Adding `export PATH="$PWD/myenv/bin:$PATH"` and `export VIRTUAL_ENV="$PWD/myenv"` to your shell is purely for convenience.

---

## Part 2: Building Your Own Python Package Manager (Replacing `pip`)

A Python package manager only needs to do three things: **resolve/fetch archives**, **place modules or compiled C/C++ shared objects (`.so`) into `site-packages`**, and **register entry-point scripts** in `bin/`.

### 1. How Python Discovers Your Packages
When your custom package manager installs a package into `$ENV_DIR/lib/python3.X/site-packages/`, Python recognizes three formats out of the box:
* **Pure Python packages**: A directory containing `__init__.py` and `.py` files.
* **Compiled C/C++/Assembly extensions**: A compiled shared library named `<module_name>.cpython-312-x86_64-linux-gnu.so` (or simply `<module_name>.so`) placed directly in `site-packages/`.
* **`.pth` (Path Configuration) files**: Any plain text file ending in `.pth` inside `site-packages/` containing absolute or relative directory paths (one per line). Python appends every path listed in a `.pth` file to `sys.path` at startup—ideal for linking local codebases without copying files.

### 2. Minimal Custom Package Manager Architecture (in Python)
Below is a self-contained package manager (`mypm.py`) using only the Python standard library (`tarfile`, `json`, `hashlib`, `os`, `shutil`, `sysconfig`). It supports installing from local directories (editable links via `.pth`), installing `.tar.gz`/`.tar.zst` archives from your own repository, tracking installed manifests, and removing packages.

```python
#!/usr/bin/env python3
import hashlib
import json
import os
import shutil
import sys
import sysconfig
import tarfile
from pathlib import Path

SITE_PACKAGES = Path(sysconfig.get_paths()["purelib"])
BIN_DIR = Path(sys.prefix) / "bin"
DB_DIR = SITE_PACKAGES / ".mypm-db"


def init_db():
    DB_DIR.mkdir(parents=True, exist_ok=True)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def link_local(pkg_name: str, source_dir: str):
    '''Links a local codebase into the environment without copying (editable install).'''
    init_db()
    abs_src = Path(source_dir).resolve()
    pth_file = SITE_PACKAGES / f"{pkg_name}.pth"
    pth_file.write_text(f"{abs_src}\n", encoding="utf-8")

    manifest = {"name": pkg_name, "type": "link", "files": [str(pth_file)]}
    (DB_DIR / f"{pkg_name}.json").write_text(json.dumps(manifest, indent=2))
    print(f"Linked {pkg_name} -> {abs_src}")


def install_archive(pkg_name: str, archive_path: str):
    '''Extracts a custom package archive (.tar.gz) into site-packages and records every file.'''
    init_db()
    archive = Path(archive_path).resolve()
    installed_files = []

    with tarfile.open(archive, "r:*") as tf:
        # Expect archive layout:
        #   lib/<package_files_or_.so>
        #   bin/<executable_scripts> (optional)
        for member in tf.getmembers():
            if member.isdir():
                continue
            parts = Path(member.name).parts
            if parts[0] == "lib" and len(parts) > 1:
                rel = Path(*parts[1:])
                dest = SITE_PACKAGES / rel
            elif parts[0] == "bin" and len(parts) > 1:
                rel = Path(*parts[1:])
                dest = BIN_DIR / rel
            else:
                continue

            dest.parent.mkdir(parents=True, exist_ok=True)
            with tf.extractfile(member) as src, open(dest, "wb") as dst:
                shutil.copyfileobj(src, dst)
            if parts[0] == "bin":
                dest.chmod(0o755)
            installed_files.append(str(dest))

    manifest = {
        "name": pkg_name,
        "type": "archive",
        "sha256": sha256_file(archive),
        "files": installed_files,
    }
    (DB_DIR / f"{pkg_name}.json").write_text(json.dumps(manifest, indent=2))
    print(f"Installed {pkg_name} ({len(installed_files)} files)")


def remove(pkg_name: str):
    '''Cleanly removes all files tracked in the package manifest.'''
    manifest_file = DB_DIR / f"{pkg_name}.json"
    if not manifest_file.exists():
        print(f"Package '{pkg_name}' is not installed.")
        return

    manifest = json.loads(manifest_file.read_text())
    for fpath in manifest["files"]:
        p = Path(fpath)
        if p.exists() or p.is_symlink():
            p.unlink()
    manifest_file.unlink()
    print(f"Removed {pkg_name}")


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "link":
        link_local(sys.argv[2], sys.argv[3])
    elif cmd == "install":
        install_archive(sys.argv[2], sys.argv[3])
    elif cmd == "remove":
        remove(sys.argv[2])
```

### 3. Workflow Comparison: `pip`/`venv` vs. Your Custom Stack

| Feature | Standard (`venv` + `pip`) | Custom (`pyvenv.cfg` + `mypm`) |
| :--- | :--- | :--- |
| **Environment Isolation** | `python3 -m venv env` | `mkdir` + symlink `python3` + write `pyvenv.cfg` |
| **Local Development** | `pip install -e ./mylib` (creates `.egg-link` or editable finder) | Write `/path/to/mylib` into `site-packages/mylib.pth` |
| **Binary / C Extensions** | Precompiled `.whl` (ZIP files) from PyPI | `.tar.gz`/`.tar.zst` containing `.py` and compiled `.so` files |
| **Dependency Resolution** | SAT/backtracking solver over PyPI metadata | DAG topological sort over your own `manifest.json` index |
| **OS Integration** | Separate from system package manager | Can share the exact same archive format and repository as your OS package manager |

### 4. Adding Remote Repositories & Dependency Resolution
To scale `mypm.py` into a full network package manager:
1. **Repository Index**: Host a single signed `index.json` file on your server mapping `"package_name": {"version": "1.0.0", "url": "...", "sha256": "...", "deps": ["core_math"]}`.
2. **Download**: Use `urllib.request.urlretrieve()` from the standard library to fetch the archive, verify its SHA-256 hash against `index.json`, and pass it to `install_archive()`.
3. **CLI Entry Points**: For runnable Python tools, either place an executable script with `#!/usr/bin/env python3` inside `myenv/bin/` or generate a tiny wrapper script that imports your module and calls `main()`.
