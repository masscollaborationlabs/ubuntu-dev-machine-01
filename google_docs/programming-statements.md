In programming, a **statement** is the smallest complete unit of execution that a compiler or interpreter can run to perform a standalone, meaningful task. Much like a complete sentence in natural language, it instructs the computer to carry out a specific action.

### Core Types of Statements
* **Declaration Statements.** Define a new variable or constant in memory. Example: `int x;`
* **Expression Statements.** Expressions that produce a value and are turned into a command by adding a semicolon (`;`). Assignments and function calls fall into this category. Example: `x = 5;` or `printf("Hello");`
* **Control Flow Statements.** Direct the execution order of a program based on conditions or loops:
  * **Selection Statements:** `if`, `else`, `switch`
  * **Iteration/Loop Statements:** `for`, `while`, `do-while`
  * **Jump Statements:** `return`, `break`, `continue`, `goto`
* **Compound Statements (Blocks).** Multiple statements grouped together inside curly braces (`{ ... }`) so they execute as a single unit.

### Statement vs. Expression
Two of the most commonly confused concepts in programming are **statements** and **expressions**. The core difference comes down to whether or not they produce a value:

| Feature | Statement | Expression |
| :--- | :--- | :--- |
| **Core Purpose** | Performs an action or controls program flow. | Evaluates to produce a new value. |
| **Returns a Value** | Does not directly return a value. | Always reduces to a value. |
| **Scope Relationship** | Can contain one or more expressions inside it. | Not a standalone command; acts as part of a statement. |
| **Example (C / C++)** | `if (x > 5) { return 1; }` | `2 + 3`, `x > 5`, `getMax()` |

*(Note: This distinction is strict in languages like C, C++, Rust, and Go; for instance, an `if` block in C does not directly return a value, whereas in Rust, `if` blocks can also be used as expressions to yield a value.)*
