Understood, Mert. Your original game engine will follow a **GNU AGPLv3-or-later licensing policy across the entire codebase**.
## Game Engine Licensing Policy
**License:** GNU Affero General Public License, version 3 or any later version   **SPDX identifier:** `AGPL-3.0-or-later`

This will apply to all original components:

| Component | License |
| --- | --- |
| GNU Assembler routines | AGPLv3-or-later |
| C libraries | AGPLv3-or-later |
| C++ engine core | AGPLv3-or-later |
| Python development tools | AGPLv3-or-later |
| GNU Guile Scheme scripts | AGPLv3-or-later |
| Rendering and physics modules | AGPLv3-or-later |
| Game editor | AGPLv3-or-later |
| Engine SDK and utilities | AGPLv3-or-later |
### Repository Policy
Every original source file should contain:

```
// SPDX-License-Identifier: AGPL-3.0-or-later
// Copyright (C) 2026 Mert
```

The repository should also contain:

```
LICENSE
COPYING
README.md
CONTRIBUTING.md
```
### Important Licensing Considerations
1. **Copyleft:** Modified versions distributed to others must comply with the AGPL's corresponding-source requirements.

2. **Network interaction:** AGPLv3 includes additional source-access obligations for certain modified programs interacting with users over a network.

3. **Dependencies:** Third-party libraries retain their own licenses. You must verify their compatibility with AGPLv3.

4. **Game distribution:** Games incorporating or linking to AGPL-covered engine code may themselves become subject to AGPL obligations. This requires particular attention when designing your engine SDK and plugin interfaces.

5. **Contributions:** Contributors should agree to submit original contributions under `AGPL-3.0-or-later`.

**One distinction:** You can license all original engine code under AGPLv3-or-later, but that does not automatically change the licenses of third-party dependencies.

Your licensing decision therefore establishes a strong copyleft foundation for the project, including its engine, scripting integrations, editor, and development utilities.
