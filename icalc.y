/* iCalc.y - YACC grammar file for a simple cmd-line integer calculator.
 *
 * See the corresponding calc.l file for the specification of the tokens.
 *
 * See Makefile.bison or Makefile.yacc to build the icalc executable using
 * flex/bison or lex/yacc.
 *
 * Originally written by Dr. Lavender
 *
 * Extended with Chabacano control statements:
 *
 *   imprimi(expr or "text", ...)          print
 *   si expr { ... }                        if
 *   si expr { ... } sino si expr { ... }   if / else if
 *   si expr { ... } sino { ... }           if / else
 *   mientras expr { ... }                  while
 *   para (init; cond; step) { ... }        for
 *
 * Because loops must run their bodies many times, the grammar now builds a
 * small syntax tree (struct node) and evaluates it with eval()/exec() instead
 * of computing values directly inside the actions.
 *
 * Inside { } statements are separated by newlines or ';'.
 * "sino" must be on the same line as the closing "}" of the "si" block:
 *     si a > 0 { ... } sino { ... }
 */

%{
/* put C definitions here that are needed for the actions
 * associated with the grammar rules.
 */

#include <stdio.h>
#include <math.h>
#include <stdlib.h>
#include <limits.h>
#include <unistd.h>
int registers[26] = {0};

/* show the "icalc: " prompt only when typing at a terminal,
 * not when input comes from a file (./icalc < input.txt) */
int interactive = 0;
#define PROMPT() do { if (interactive) { printf("icalc: "); fflush(stdout); } } while (0)
int yylex(); // Declare yylex function
void yyerror(const char *s); // Declare yyerror function

/* syntax tree helpers - implemented after the grammar rules */
struct node;
struct node *mk(int kind, int op, int ival, struct node *a, struct node *b,
                struct node *c, struct node *d);
struct node *mkstr(char *s);
struct node *append(struct node *list, struct node *item);
int  eval(struct node *n);
void exec(struct node *n);
void show_value(struct node *n);

enum { N_NUM, N_REG, N_BIN, N_NEG, N_ASSIGN, N_PREINC, N_PREDEC, N_POSTINC,
       N_POSTDEC, N_ABS, N_MIN, N_MAX, N_TERN, N_STR, N_PRINT, N_IF,
       N_WHILE, N_FOR, N_BLOCK };
%}

%union {
    int          ival;   /* NUM value or REG index */
    char        *sval;   /* STRING text */
    struct node *np;     /* syntax tree */
}

/* define the tokens returned by the lexer specified in icalc.l */

%token LPAREN RPAREN LBRACKET RBRACKET MAXINTCONST MININTCONST ABS MIN MAX COMMA UMINUS
%token LBRACE RBRACE SEMI
%token IMPRIMI SI SINO PARA MIENTRAS
%token <ival> REG
%token <ival> NUM
%token <sval> STRING

/* operator precedence, LOWEST first (C-like order) */
%right PLUSEQ MINUSEQ MULTEQ DIVEQ MODEQ EQUAL
%right TRUE FALSE          /* cond true a false b  (ternary) */
%left OR
%left AND
%left ISEQ NOTEQ
%left LSEQ LS GREQ GR
%left MINUS PLUS
%left MULT DIV MOD
%left UMINUS
%right EXPO
%left INC DEC

%type <np> expr assignments simple control stmt stmts block
%type <np> if_stmt else_part print_args print_arg opt_simple opt_expr

/* the grammar "start" symbol */

%start repl

%%  /* begin grammar rules section */

/* repl is the start symbol which yyparse (see below) "calls" to
 * start the execution of the parser, but it doesn't parse anything,
 * it just issues a prompt (the Read part of the REPL) and then transfers
 * control to the 'input' rule which EVALualtes an expression, Prints the
 * answer, and issues another prompt (the LOOP) until EOF is reached.
 */

repl:  /* empty */  { PROMPT(); }
    | repl input '\n'
    | repl error '\n' { yyerrok; PROMPT(); }
    ;

input:
    /* empty line */                { PROMPT(); }
    | simple                        { show_value($1); PROMPT(); }
    | simple SEMI                   { show_value($1); PROMPT(); }
    | control                       { exec($1); PROMPT(); }
    ;

/* an expression or an assignment - both produce a value */
simple:
    expr
    | assignments
    ;

/* Chabacano statements */
control:
    IMPRIMI LPAREN print_args RPAREN      { $$ = mk(N_PRINT, 0, 0, $3, 0, 0, 0); }
    | if_stmt
    | MIENTRAS expr block                 { $$ = mk(N_WHILE, 0, 0, $2, $3, 0, 0); }
    | PARA LPAREN opt_simple SEMI opt_expr SEMI opt_simple RPAREN block
                                          { $$ = mk(N_FOR, 0, 0, $3, $5, $7, $9); }
    ;

if_stmt:
    SI expr block else_part               { $$ = mk(N_IF, 0, 0, $2, $3, $4, 0); }
    ;

else_part:
    /* empty */                           { $$ = NULL; }
    | SINO block                          { $$ = $2; }
    | SINO if_stmt                        { $$ = $2; }   /* sino si ... */
    ;

print_args:
    print_arg                             { $$ = $1; }
    | print_args COMMA print_arg          { $$ = append($1, $3); }
    ;

print_arg:
    expr
    | STRING                              { $$ = mkstr($1); }
    ;

opt_simple:
    /* empty */                           { $$ = NULL; }
    | simple
    ;

opt_expr:
    /* empty */                           { $$ = NULL; }
    | expr
    ;

/* a block is { stmt; stmt \n stmt ... } */
block:
    LBRACE stmts RBRACE                   { $$ = mk(N_BLOCK, 0, 0, $2, 0, 0, 0); }
    | LBRACE stmts stmt RBRACE            { $$ = mk(N_BLOCK, 0, 0, append($2, $3), 0, 0, 0); }
    ;

stmts:
    /* empty */                           { $$ = NULL; }
    | stmts sep                           { $$ = $1; }
    | stmts stmt sep                      { $$ = append($1, $2); }
    ;

sep:
    '\n'
    | SEMI
    ;

stmt:
    simple
    | control
    ;

expr:
    expr PLUS expr 		            { $$ = mk(N_BIN, PLUS,  0, $1, $3, 0, 0); }
	| expr MINUS expr 	        	{ $$ = mk(N_BIN, MINUS, 0, $1, $3, 0, 0); }
    | expr MULT expr 	        	{ $$ = mk(N_BIN, MULT,  0, $1, $3, 0, 0); }
    | expr DIV expr 		        { $$ = mk(N_BIN, DIV,   0, $1, $3, 0, 0); }
    | expr MOD expr                 { $$ = mk(N_BIN, MOD,   0, $1, $3, 0, 0); }
	| LPAREN expr RPAREN            { $$ = $2; }
	| NUM 			            	{ $$ = mk(N_NUM, 0, $1, 0, 0, 0, 0); }
    | REG                           { $$ = mk(N_REG, 0, $1, 0, 0, 0, 0); }
    | REG EQUAL expr                { $$ = mk(N_ASSIGN, EQUAL, $1, $3, 0, 0, 0); }
    | REG INC      { $$ = mk(N_POSTINC, 0, $1, 0, 0, 0, 0); }  // Postfix increment
    | REG DEC      { $$ = mk(N_POSTDEC, 0, $1, 0, 0, 0, 0); }  // Postfix decrement
    | INC REG      { $$ = mk(N_PREINC,  0, $2, 0, 0, 0, 0); }  // Prefix increment
    | DEC REG      { $$ = mk(N_PREDEC,  0, $2, 0, 0, 0, 0); }  // Prefix decrement
    | MINUS expr %prec UMINUS       { $$ = mk(N_NEG, 0, 0, $2, 0, 0, 0); }
    | PLUS expr                     { $$ = $2; }
    | MAXINTCONST                   { $$ = mk(N_NUM, 0, INT_MAX, 0, 0, 0, 0); }
    | MININTCONST                   { $$ = mk(N_NUM, 0, INT_MIN, 0, 0, 0, 0); }
    | expr EXPO expr                { $$ = mk(N_BIN, EXPO, 0, $1, $3, 0, 0); }
    | ABS LPAREN expr RPAREN            { $$ = mk(N_ABS, 0, 0, $3, 0, 0, 0); }
    | MIN LPAREN expr COMMA expr RPAREN { $$ = mk(N_MIN, 0, 0, $3, $5, 0, 0); }
    | MAX LPAREN expr COMMA expr RPAREN { $$ = mk(N_MAX, 0, 0, $3, $5, 0, 0); }
    | expr ISEQ expr                    { $$ = mk(N_BIN, ISEQ,  0, $1, $3, 0, 0); }
    | expr NOTEQ expr                   { $$ = mk(N_BIN, NOTEQ, 0, $1, $3, 0, 0); }
    | expr GREQ expr                    { $$ = mk(N_BIN, GREQ,  0, $1, $3, 0, 0); }
    | expr GR expr                      { $$ = mk(N_BIN, GR,    0, $1, $3, 0, 0); }
    | expr LSEQ expr                    { $$ = mk(N_BIN, LSEQ,  0, $1, $3, 0, 0); }
    | expr LS expr                      { $$ = mk(N_BIN, LS,    0, $1, $3, 0, 0); }
    | expr OR expr                      { $$ = mk(N_BIN, OR,    0, $1, $3, 0, 0); }
    | expr AND expr                     { $$ = mk(N_BIN, AND,   0, $1, $3, 0, 0); }
    | expr TRUE expr FALSE expr         { $$ = mk(N_TERN, 0, 0, $1, $3, $5, 0); }
	;

assignments:
    REG PLUSEQ expr                 { $$ = mk(N_ASSIGN, PLUSEQ,  $1, $3, 0, 0, 0); }
    | REG MINUSEQ expr              { $$ = mk(N_ASSIGN, MINUSEQ, $1, $3, 0, 0, 0); }
    | REG MULTEQ expr               { $$ = mk(N_ASSIGN, MULTEQ,  $1, $3, 0, 0, 0); }
    | REG DIVEQ expr                { $$ = mk(N_ASSIGN, DIVEQ,   $1, $3, 0, 0, 0); }
    | REG MODEQ expr                { $$ = mk(N_ASSIGN, MODEQ,   $1, $3, 0, 0, 0); }
    ;



%% /* end grammar rules */

/* ---------- syntax tree ---------- */

struct node {
    int kind;            /* N_xxx */
    int op;              /* operator token for N_BIN / N_ASSIGN */
    int ival;            /* number, or register index */
    char *sval;          /* N_STR text */
    struct node *a, *b, *c, *d;   /* children */
    struct node *next;   /* next item in a statement / print list */
};

struct node *mk(int kind, int op, int ival, struct node *a, struct node *b,
                struct node *c, struct node *d)
{
    struct node *n = calloc(1, sizeof *n);
    n->kind = kind; n->op = op; n->ival = ival;
    n->a = a; n->b = b; n->c = c; n->d = d;
    return n;
}

struct node *mkstr(char *s)
{
    struct node *n = mk(N_STR, 0, 0, 0, 0, 0, 0);
    n->sval = s;
    return n;
}

/* add item to the end of a linked list */
struct node *append(struct node *list, struct node *item)
{
    struct node *p;
    if (list == NULL) return item;
    for (p = list; p->next; p = p->next) ;
    p->next = item;
    return list;
}

static void divzero(void)
{
    fprintf(stderr, "Undefined\nexiting...");
    exit(1);
}

static int binop(int op, int x, int y)
{
    switch (op) {
    case PLUS:  return x + y;
    case MINUS: return x - y;
    case MULT:  return x * y;
    case DIV:   if (y == 0) divzero(); return x / y;
    case MOD:   if (y == 0) divzero(); return x % y;
    case ISEQ:  return x == y;
    case NOTEQ: return x != y;
    case GREQ:  return x >= y;
    case GR:    return x > y;
    case LSEQ:  return x <= y;
    case LS:    return x < y;
    case OR:    return x || y;
    case AND:   return x && y;
    case EXPO: {
        double result = pow((double)x, (double)y);
        if (result >= INT_MAX) return INT_MAX;
        if (result <= INT_MIN) return INT_MIN;
        return (int)result;
    }
    }
    return 0;
}

/* evaluate an expression (or assignment) and return its value */
int eval(struct node *n)
{
    int *r;
    if (n == NULL) return 1;   /* empty for-loop condition = always true */
    r = &registers[n->ival];
    switch (n->kind) {
    case N_NUM:     return n->ival;
    case N_REG:     return *r;
    case N_BIN:     return binop(n->op, eval(n->a), eval(n->b));
    case N_NEG:     return -eval(n->a);
    case N_POSTINC: return (*r)++;
    case N_POSTDEC: return (*r)--;
    case N_PREINC:  return ++(*r);
    case N_PREDEC:  return --(*r);
    case N_ABS:     return abs(eval(n->a));
    case N_MIN:     return fmin(eval(n->a), eval(n->b));
    case N_MAX:     return fmax(eval(n->a), eval(n->b));
    case N_TERN:    return eval(n->a) ? eval(n->b) : eval(n->c);
    case N_ASSIGN: {
        int v = eval(n->a);
        switch (n->op) {
        case EQUAL:   *r = v; break;
        case PLUSEQ:  *r += v; break;
        case MINUSEQ: *r -= v; break;
        case MULTEQ:  *r *= v; break;
        case DIVEQ:   *r = binop(DIV, *r, v); break;
        case MODEQ:   *r = binop(MOD, *r, v); break;
        }
        return *r;
    }
    default:        exec(n); return 0;   /* a statement */
    }
}

/* evaluate a top-level line and print its value. When reading from a file,
 * nothing is echoed - only imprimi(...) produces output. */
void show_value(struct node *n)
{
    int v = eval(n);
    if (interactive)          /* from a file, only imprimi prints */
        printf("%d\n", v);
}

/* execute a statement */
void exec(struct node *n)
{
    struct node *p;
    if (n == NULL) return;
    switch (n->kind) {
    case N_BLOCK:                       /* list of wrapped statements */
        for (p = n->a; p; p = p->next)
            exec(p);
        break;
    case N_PRINT:                       /* imprimi(...) */
        for (p = n->a; p; p = p->next) {
            if (p != n->a) printf(" ");
            if (p->kind == N_STR) printf("%s", p->sval);
            else                  printf("%d", eval(p));
        }
        printf("\n");
        break;
    case N_IF:                          /* si / sino si / sino */
        if (eval(n->a)) exec(n->b);
        else            exec(n->c);
        break;
    case N_WHILE:                       /* mientras */
        while (eval(n->a)) exec(n->b);
        break;
    case N_FOR:                         /* para */
        for (eval(n->a); eval(n->b); eval(n->c))
            exec(n->d);
        break;
    default:                            /* expression statement */
        eval(n);
        break;
    }
}

/* yacc helper functions:
 *
 * yyerror - called by yyparse when a parser error is encountered
 *
 * yywrap - called by yyparse when end-of-file is reached.
 * It must return a non-zero value to cause yyparse to exit.
 */

void yyerror (const char* msg) {
    fprintf(stderr, "Syntax error: %s\n", msg);
}
int yywrap () 		{ if (interactive) fprintf(stderr, "exiting...\n"); return (1); }

/* main function that invokes the generated parser by calling yyparse.
 * yyparse is a Yacc function that that automatically calls  the
 * lexical analyzer generated by Lex to fetch tokens for the parser.
 */

int main ()
{
    interactive = isatty(fileno(stdin));

    if (interactive)
        printf("Welcome to iCalc 1.0. Copyright 2010. Use <ctrl-d> to exit.\n");

    /* call the yacc generated parser entry point for this grammar */

    yyparse();  /* call the start rule to begin parsing and evaluating exprs */
}
