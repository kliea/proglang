# Prefer Homebrew bison/flex if present; fall back to macOS built-ins.
BISON := $(firstword $(wildcard /opt/homebrew/opt/bison/bin/bison) bison)
FLEX  := $(firstword $(wildcard /opt/homebrew/opt/flex/bin/flex) flex)
CC    ?= cc

icalc: icalc.tab.c lex.yy.c
	$(CC) -o $@ icalc.tab.c lex.yy.c -lm

icalc.tab.c icalc.tab.h: icalc.y
	$(BISON) -d icalc.y

lex.yy.c: icalc.l icalc.tab.h
	$(FLEX) icalc.l

clean:
	rm -f icalc icalc.tab.c icalc.tab.h lex.yy.c

.PHONY: clean
