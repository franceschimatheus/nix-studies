# Module 1 — The Nix Expression Language

## Why Nix needs its own language

Nix doesn't use JSON, YAML, or shell scripts to describe packages and
environments. It uses a **pure, lazy, functional language** called the Nix
expression language (often just called "Nix").

Three properties make it special:

| Property | What it means |
|----------|--------------|
| **Pure** | Functions have no side-effects. The same input always produces the same output. |
| **Lazy** | Expressions are only evaluated when their value is actually needed. |
| **Functional** | Functions are first-class values; everything is an expression (returns a value). |

These properties are the foundation of Nix's reproducibility guarantee.

---

## 1.1 Primitive types

```nix
# Integers
42
-7

# Floats
3.14

# Booleans
true
false

# Null
null

# Strings (double-quoted)
"hello world"

# Multi-line strings (two single-quotes — called "indented strings")
''
  line one
  line two
''

# Paths — note: no quotes, and must contain a slash
/home/user/file.txt
./relative/path        # relative to the file that contains this expression
```

> **Key insight:** Paths are a distinct type, not strings. Nix tracks them
> specially so it can copy them into the Nix store.

---

## 1.2 String interpolation

Use `${ }` to embed any expression inside a string:

```nix
let
  name = "world";
in
  "hello ${name}"       # => "hello world"
```

---

## 1.3 Lists

Nix lists use **space separation** (not commas):

```nix
[ 1 2 3 ]
[ "a" "b" "c" ]
[ true 42 "mixed" ]     # lists can mix types
```

---

## 1.4 Attribute sets (the most important type!)

An **attribute set** (attrset) is like a dictionary / object. It maps string
keys to values.

```nix
{
  name  = "alice";
  age   = 30;
  admin = true;
}
```

Access a field with `.`:

```nix
let person = { name = "alice"; age = 30; };
in person.name          # => "alice"
```

Nested attrsets:

```nix
{
  user = {
    name = "alice";
    home = "/home/alice";
  };
}
```

Access nested fields:

```nix
config.user.name
```

### Recursive attrsets (`rec`)

Normally, attributes in a set cannot reference each other. Use `rec` to allow it:

```nix
rec {
  x = 1;
  y = x + 1;   # can reference x because of rec
}
```

---

## 1.5 `let … in` — local bindings

`let` creates local variables that are visible only inside the `in` expression:

```nix
let
  x = 10;
  y = 20;
in
  x + y         # => 30
```

This is the primary way to define intermediate values. There are no "statements"
in Nix — everything is an **expression** that produces a value.

---

## 1.6 Functions

Functions are written as `argument: body`. They always take exactly **one**
argument (they're curried):

```nix
# A function that doubles its argument
x: x * 2

# Call it
(x: x * 2) 5   # => 10
```

### Named functions with `let`

```nix
let
  double = x: x * 2;
  triple = x: x * 3;
in
  double (triple 4)     # => 24
```

### Multi-argument functions (currying)

```nix
let
  add = x: y: x + y;
in
  add 3 4               # => 7
  # equivalent to: (add 3) 4
```

### Attribute set argument (destructuring) — very common in Nix!

Most real Nix code passes an attrset and destructures it:

```nix
let
  greet = { name, greeting ? "Hello" }: "${greeting}, ${name}!";
in
  greet { name = "Alice"; }                      # => "Hello, Alice!"
  greet { name = "Bob"; greeting = "Hi"; }       # => "Hi, Bob!"
```

The `?` provides a **default value**. The `@` pattern lets you also capture
the whole set:

```nix
args@{ name, ... }: "Name is ${name}, all args: ${toString args}"
#      ^^^
#  `...` means "allow extra attributes"
```

---

## 1.7 `if` expressions

```nix
if true then "yes" else "no"

# More realistic
let
  x = 5;
in
  if x > 3 then "big" else "small"
```

`if` always requires both `then` and `else` — it's an **expression**, not a
statement.

---

## 1.8 `with` — bring an attrset into scope

```nix
let
  pkgs = { git = "..."; nodejs = "..."; };
in
  with pkgs; [ git nodejs ]   # same as [ pkgs.git pkgs.nodejs ]
```

You'll see `with pkgs;` constantly in Nix files.

---

## 1.9 `inherit` — shorthand for `name = name`

```nix
let
  name = "alice";
  age  = 30;
in
{
  inherit name age;     # same as: name = name; age = age;
}
```

Also works for pulling from another attrset:

```nix
{
  inherit (pkgs) git curl;    # same as: git = pkgs.git; curl = pkgs.curl;
}
```

---

## 1.10 `import` — load another `.nix` file

```nix
import ./other-file.nix
```

If the file evaluates to a function, you can call it immediately:

```nix
import ./make-package.nix { version = "1.0"; }
```

---

## 1.11 Built-in functions (`builtins`)

Nix ships with a set of built-in functions:

```nix
builtins.toString 42          # => "42"
builtins.length [ 1 2 3 ]     # => 3
builtins.map (x: x * 2) [ 1 2 3 ]  # => [ 2 4 6 ]
builtins.filter (x: x > 2) [ 1 2 3 4 ]  # => [ 3 4 ]
builtins.attrNames { a = 1; b = 2; }    # => [ "a" "b" ]
builtins.hasAttr "a" { a = 1; }         # => true
```

---

## Try it yourself

The `nix repl` command gives you an interactive Nix evaluator. Everything you
learned above can be tested there:

```
$ nix repl
nix-repl> let x = 10; in x * 2
20
nix-repl> { name = "alice"; }.name
"alice"
nix-repl> map (x: x + 1) [ 1 2 3 ]
[ 2 3 4 ]
```

### Exercises

Try these in `nix repl`:

1. Define a function `square` that returns `x * x`. Call it with `5`.
2. Create an attrset representing a package with fields: `name`, `version`, `homepage`.
3. Write a function that takes `{ name, version }` and returns the string `"name-version"`.
4. Use `builtins.filter` to keep only even numbers from `[ 1 2 3 4 5 6 ]`.
5. Use `builtins.map` and string interpolation to turn `[ "git" "curl" ]` into `[ "install git" "install curl" ]`.

---

## Exercises — solutions

<details>
<summary>Click to reveal</summary>

```nix
# 1
let square = x: x * x; in square 5     # => 25

# 2
{ name = "ripgrep"; version = "14.0"; homepage = "https://github.com/BurntSushi/ripgrep"; }

# 3
let f = { name, version }: "${name}-${version}"; in f { name = "git"; version = "2.44"; }

# 4
builtins.filter (x: builtins.div x 2 * 2 == x) [ 1 2 3 4 5 6 ]
# simpler: builtins.filter (x: x / 2 * 2 == x) [ 1 2 3 4 5 6 ]

# 5
builtins.map (p: "install ${p}") [ "git" "curl" ]
```

</details>

---

## Next

➡️ [Module 2 — Derivations: how Nix builds things](../02-derivations/README.md)
