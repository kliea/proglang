# iCalc Chabacano

An integer calculator built with Flex and Bison. It adds control statements whose keywords come from Chabacano, the Spanish-based creole spoken in Zamboanga.

## Build and run

You need `flex`, `bison` and a C compiler. On macOS, `brew install bison flex` gives you current versions, and the Makefile uses them if they're installed.

```sh
make                    # build ./icalc
./icalc                 # interactive mode, Ctrl-D to exit
./icalc < input.txt     # run a program from a file
make clean              # remove the built and generated files
```

In interactive mode, icalc shows an `icalc:` prompt and prints the value of every line you enter. When reading from a file it prints only what `imprimi` outputs.

## Keywords

| Chabacano | English | Example |
|---|---|---|
| `imprimi` | print | `imprimi("suma", s)` |
| `si` | if | `si a > 5 { ... }` |
| `sino si` | else if | `si a > 5 { ... } sino si a == 5 { ... }` |
| `sino` | else | `si a > 5 { ... } sino { ... }` |
| `para` | for | `para (i = 1; i <= 5; i++) { ... }` |
| `mientras` | while | `mientras c > 0 { ... }` |

### `imprimi`: print

Takes one or more arguments separated by commas. Each argument is a string in double quotes or an integer expression. The arguments print on one line, separated by spaces.

```
imprimi("Bienvenido!")
imprimi("a + b =", a + b)
```

### `si`, `sino si`, `sino`: if, else if, else

The condition is an expression; any nonzero value counts as true. You can chain as many `sino si` branches as you need.

```
si n > 0 { imprimi("positivo") } sino si n == 0 { imprimi("cero") } sino { imprimi("negativo") }
```

`sino` must go on the same line as the `}` that closes the block before it. Writing `}` at the end of one line and `sino` at the start of the next is a syntax error.

### `para`: for

It works like C's `for`: an initializer, a condition and a step, separated by `;`. Any of the three may be left empty, and an empty condition loops forever.

```
para (i = 1; i <= 5; i++) { imprimi("i =", i) }
```

### `mientras`: while

Runs the block for as long as the condition is nonzero.

```
c = 3
mientras c > 0 {
  imprimi("cuenta", c)
  c--
}
```

## Blocks

Every body goes in `{ }`, even if it has only one statement. Inside a block, separate statements with newlines or `;`, and nest blocks as deeply as you like.

```
s = 0
para (i = 1; i <= 10; i++) {
  s += i
  si i % 2 == 0 { imprimi("par", i) }
}
imprimi("suma =", s)
```

## Expressions

- **Variables:** the 26 single lowercase letters `a` to `z`. Each holds an integer and starts at 0.
- **Numbers:** integer literals, plus `MAXINT` and `MININT`.
- **Operators:** listed from highest to lowest precedence.

| Operators | Meaning |
|---|---|
| `++` `--` | increment and decrement, prefix or postfix |
| `^` | power (right-associative) |
| `-x` `+x` | unary minus and plus |
| `*` `/` `%` | multiply, divide, remainder |
| `+` `-` | add, subtract |
| `<` `<=` `>` `>=` | comparison (1 or 0) |
| `==` `!=` | equality (1 or 0) |
| `&&` | logical and |
| `\|\|` | logical or |
| `c true x false y` | conditional: `x` if `c` is nonzero, otherwise `y` |
| `=` `+=` `-=` `*=` `/=` `%=` | assignment |

- **Functions:** `abs(x)`, `min(x, y)`, `max(x, y)`.
- **Division by zero:** dividing or taking a remainder by zero prints `Undefined` and stops the program.

## Example

[input.txt](input.txt) and [demo.txt](demo.txt) are sample programs that use every keyword. Running `./icalc < input.txt` prints:

```
Bienvenido na iCalc Chabacano!
a + b = 13
a % b = 1
mas grande el a
cero
i = 1
...
suma de 1 hasta 10 = 55
5! = 120
```

## Files

| File | Contents |
|---|---|
| `icalc.l` | Flex lexer: tokens and the Chabacano keywords |
| `icalc.y` | Bison grammar, plus the syntax tree and the evaluator |
| `Makefile` | build rules |
