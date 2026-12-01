---
name: monkeyc-style
description: Monkey C coding conventions and style rules. Use when writing, refactoring, or reviewing Monkey C source (.mc files).
---

# Monkey C Style

Two sources of truth, consulted on demand:

## Garmin official conventions (always apply)

- One class per source file.
- Modules/Classes: `UpperCamelCase`. Functions: `lowerCamelCase`. Private members: `_lowerCamelCase`. Enums: `PREFIX_VALUE`.
- Avoid pure global variables; wrap constants in a module.
- Omit `public` keyword (members are public by default).
- First line of `initialize()`: call superclass `initialize()`.
- Four-space indent. Opening brace on same line.

## Deep reference (consult per topic)

Full guide lives at `style-guide/README.md` (git submodule, upstream: [douglasr/monkeyc-style-guide](https://github.com/douglasr/monkeyc-style-guide)).

To consult a section, grep its heading then read from that line:

```bash
grep -n "^## <Section>" style-guide/README.md
```

Available sections:

| Section | Topic |
|---------|-------|
| Source Code Layout | Indent, braces, line length, whitespace |
| Naming Conventions | Identifiers, prefixes, constants |
| Flow of Control | Ternary, switch, boolean operators |
| Exceptions | Catch strategy, fatal errors |
| Assignment & Comparison | Null checks |
| Functions | Return types, explicit return |
| Classes | Initialize, visibility, POMO |
| Modules | Global avoidance, `$.` prefix |
| Monkey Types | `import` vs `using`, type annotations, containers, `has` |
| Annotations | `(:debug)`, `(:release)`, `(:test)`, device-specific |
| Comments | `//!` doc comments, rationale comments |
| Comment Annotations | TODO, FIXME, HACK |
| Collections | Typed arrays and dictionaries |
| Numbers | Integer types, overflow |
| Strings | Concatenation, formatting |
| Resources | `loadResource` timing, scope |
| Memory & Performance | Hot paths, allocation, WeakReference |
| Files & Project Layout | File naming, barrel structure |
| Unit Tests | `(:test)`, monkeydo test runner |
| Tooling | Compiler flags, typecheck levels |

Read only the section(s) relevant to the current task. Do not load the full file.
