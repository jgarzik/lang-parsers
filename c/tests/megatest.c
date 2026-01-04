/*
 * megatest.c - Comprehensive C99 syntax test file
 *
 * This file exercises all major C99 language features to test the parser.
 * It should parse successfully but is not meant to be compiled.
 */

/* ========== 1. Integer Literals ========== */

int decimal_int = 42;
int zero = 0;
int negative = -100;

/* Octal literals */
int octal1 = 0777;
int octal2 = 0123;

/* Hexadecimal literals */
int hex1 = 0x1A2B;
int hex2 = 0XABCD;
int hex3 = 0xDeAdBeEf;

/* Integer suffixes */
unsigned int u1 = 100U;
long l1 = 100L;
unsigned long ul1 = 100UL;
unsigned long ul2 = 100LU;
long long ll1 = 100LL;
unsigned long long ull1 = 100ULL;
unsigned long long ull2 = 100LLU;

/* ========== 2. Floating-Point Literals ========== */

float f1 = 3.14f;
float f2 = 3.14F;
double d1 = 3.14159265358979;
long double ld1 = 3.14159265358979L;

/* Scientific notation */
double sci1 = 1e10;
double sci2 = 1E-5;
double sci3 = 3.14e+2;
double sci4 = .5e3;
double sci5 = 5.e-3;

/* Hex floats (C99) */
double hf1 = 0x1.8p3;
double hf2 = 0xA.Bp-2;

/* ========== 3. Character Literals ========== */

char c1 = 'a';
char c2 = '5';
char c3 = '#';

/* Escape sequences */
char esc1 = '\n';
char esc2 = '\t';
char esc3 = '\r';
char esc4 = '\\';
char esc5 = '\'';
char esc6 = '\"';
char esc7 = '\0';
char esc8 = '\a';
char esc9 = '\b';
char esc10 = '\f';
char esc11 = '\v';
char esc12 = '\?';

/* Octal and hex character escapes */
char oct1 = '\123';
char oct2 = '\7';
char hex_c = '\x41';

/* ========== 4. String Literals ========== */

char *str1 = "Hello, World!";
char *str2 = "";
char *str3 = "Line 1\nLine 2\tTabbed";
char *str4 = "Quote: \"Hello\"";
char *str5 = "Backslash: \\";

/* Adjacent string concatenation */
char *str6 = "Hello, " "World!";
char *str7 = "Part 1 "
             "Part 2 "
             "Part 3";

/* ========== 5. Basic Declarations ========== */

int a, b, c;
int x = 1, y = 2, z = 3;

/* Type qualifiers */
const int const_val = 100;
volatile int volatile_val;
const volatile int cv_val = 50;

/* Storage classes */
static int static_var = 0;
extern int extern_var;
/* Note: register is only valid at block scope, tested in test_arithmetic() */

/* ========== 6. Pointer Declarations ========== */

int *ptr1;
int **ptr2;
int ***ptr3;

const int *ptr_to_const;
int *const const_ptr = 0;
const int *const const_ptr_to_const = 0;

/* Restrict qualifier (C99) */
int *restrict restricted_ptr;

/* ========== 7. Array Declarations ========== */

int arr1[10];
int arr2[3] = {1, 2, 3};
int arr3[] = {1, 2, 3, 4, 5};

/* Multi-dimensional arrays */
int matrix[3][4];
int cube[2][3][4];
int init_matrix[2][3] = {{1, 2, 3}, {4, 5, 6}};

/* ========== 8. Arithmetic Operators ========== */

void test_arithmetic(void) {
    int a = 10, b = 3;
    register int register_var = 42;  /* register only valid at block scope */
    int add = a + b;
    int sub = a - b;
    int mul = a * b;
    int div_result = a / b;
    int mod = a % b;

    /* Unary operators */
    int neg = -a;
    int pos = +a;

    /* Increment/decrement */
    a++;
    ++a;
    b--;
    --b;

    int post_inc = a++;
    int pre_inc = ++a;
    int post_dec = b--;
    int pre_dec = --b;
}

/* ========== 9. Bitwise Operators ========== */

void test_bitwise(void) {
    unsigned int a = 0xF0F0, b = 0x0FF0;

    unsigned int and_result = a & b;
    unsigned int or_result = a | b;
    unsigned int xor_result = a ^ b;
    unsigned int not_result = ~a;

    unsigned int left_shift = a << 4;
    unsigned int right_shift = a >> 4;
}

/* ========== 10. Comparison Operators ========== */

void test_comparison(void) {
    int a = 5, b = 10;

    int lt = a < b;
    int le = a <= b;
    int gt = a > b;
    int ge = a >= b;
    int eq = a == b;
    int ne = a != b;
}

/* ========== 11. Logical Operators ========== */

void test_logical(void) {
    int a = 1, b = 0;

    int and_result = a && b;
    int or_result = a || b;
    int not_result = !a;

    /* Short-circuit evaluation */
    int short1 = (a || b++);
    int short2 = (b && a++);
}

/* ========== 12. Assignment Operators ========== */

void test_assignment(void) {
    int a = 10;

    a = 20;
    a += 5;
    a -= 3;
    a *= 2;
    a /= 4;
    a %= 3;

    a &= 0xFF;
    a |= 0x0F;
    a ^= 0x55;
    a <<= 2;
    a >>= 1;
}

/* ========== 13. Ternary Operator ========== */

void test_ternary(void) {
    int a = 5, b = 10;
    int max = (a > b) ? a : b;
    int min = (a < b) ? a : b;

    /* Nested ternary */
    int sign = (a > 0) ? 1 : (a < 0) ? -1 : 0;
}

/* ========== 14. Comma Operator ========== */

void test_comma(void) {
    int a, b, c;
    a = (b = 1, c = 2, b + c);
}

/* ========== 15. sizeof Operator ========== */

void test_sizeof(void) {
    int a;
    int arr[10];

    int size1 = sizeof(int);
    int size2 = sizeof(a);
    int size3 = sizeof(arr);
    int size4 = sizeof arr;
    int size5 = sizeof(int *);
    int size6 = sizeof(struct { int x; int y; });
}

/* ========== 16. Cast Expressions ========== */

void test_casts(void) {
    int i = 65;
    float f = 3.14f;
    void *vp;

    char c = (char)i;
    int rounded = (int)f;
    int *ip = (int *)vp;
    long l = (long)(unsigned int)i;
}

/* ========== 17. Pointer Operations ========== */

void test_pointers(void) {
    int x = 42;
    int *p = &x;
    int val = *p;

    int arr[5] = {1, 2, 3, 4, 5};
    int *ap = arr;
    int elem = *(ap + 2);

    /* Pointer arithmetic */
    ap++;
    ap--;
    ap += 2;
    ap -= 1;

    int diff = ap - arr;
}

/* ========== 18. Array Subscripting ========== */

void test_subscripts(void) {
    int arr[10];
    arr[0] = 1;
    arr[5] = arr[0] + arr[1];

    int matrix[3][4];
    matrix[0][0] = 1;
    matrix[2][3] = matrix[0][0] * 2;

    /* Pointer subscripting */
    int *p = arr;
    int val = p[3];
}

/* ========== 19. Function Declarations ========== */

/* Simple functions */
int add(int a, int b);
void do_nothing(void);
int no_args();

/* With qualifiers */
static int static_func(int x);
extern int extern_func(int x);
inline int inline_func(int x) { return x * 2; }

/* Variadic functions */
int printf(const char *format, ...);
int variadic(int count, ...);

/* Function pointers */
int (*func_ptr)(int, int);
int (*(*complex_ptr)(int))(double);

/* C99 array parameter syntax */
void array_static(int arr[static 10]);
void array_static_const(int arr[static const 10]);
void array_const(int arr[const 10]);
void array_volatile(int arr[volatile 10]);
void array_restrict(int arr[restrict 10]);
void vla_star(int n, int arr[*]);
void vla_star_const(int n, int arr[const *]);
void array_combined(int arr[const volatile restrict 10]);
void array_static_multi_qual(int arr[static const volatile 10]);
void vla_star_multi_qual(int n, int arr[const volatile *]);

/* ========== 20. Function Definitions ========== */

int simple_add(int a, int b) {
    return a + b;
}

void swap(int *a, int *b) {
    int temp = *a;
    *a = *b;
    *b = temp;
}

int factorial(int n) {
    if (n <= 1) {
        return 1;
    }
    return n * factorial(n - 1);
}

/* ========== 21. Struct Definitions ========== */

struct point {
    int x;
    int y;
};

struct rectangle {
    struct point top_left;
    struct point bottom_right;
};

/* Anonymous struct */
struct {
    int a;
    int b;
} anon_struct;

/* Forward declaration */
struct forward;

/* Struct with bit fields */
struct flags {
    unsigned int flag1 : 1;
    unsigned int flag2 : 1;
    unsigned int value : 6;
    unsigned int : 0;  /* Force alignment */
    unsigned int other : 4;
};

/* ========== 22. Union Definitions ========== */

union number {
    int i;
    float f;
    double d;
};

union variant {
    int int_val;
    float float_val;
    char str_val[16];
};

/* ========== 23. Enum Definitions ========== */

enum color {
    RED,
    GREEN,
    BLUE
};

enum status {
    OK = 0,
    ERROR = -1,
    PENDING = 1,
    DONE = 100
};

/* Trailing comma (C99) */
enum day {
    MONDAY,
    TUESDAY,
    WEDNESDAY,
};

/* ========== 24. Typedef ========== */

typedef int Integer;
typedef unsigned long size_t;
typedef char *String;
typedef int (*Comparator)(const void *, const void *);

typedef struct node {
    int data;
    struct node *next;
} Node;

typedef enum { FALSE = 0, TRUE = 1 } Boolean;

/* ========== 25. Struct/Union Member Access ========== */

void test_member_access(void) {
    struct point p;
    p.x = 10;
    p.y = 20;

    struct point *pp = &p;
    pp->x = 30;
    pp->y = 40;

    union number n;
    n.i = 42;
    n.f = 3.14f;
}

/* ========== 26. Designated Initializers (C99) ========== */

struct point p1 = { .x = 10, .y = 20 };
struct point p2 = { .y = 5, .x = 3 };

int arr_desig[10] = { [0] = 1, [5] = 10, [9] = 100 };
int arr_desig2[10] = { [3] = 3, [6] = 6, 7, 8 };

struct rectangle rect = {
    .top_left = { .x = 0, .y = 0 },
    .bottom_right = { .x = 100, .y = 100 }
};

/* ========== 27. Compound Literals (C99) ========== */

void test_compound_literals(void) {
    struct point *p = &(struct point){ 10, 20 };
    int *arr = (int[]){ 1, 2, 3, 4, 5 };

    /* As function argument */
    /* func((struct point){ 1, 2 }); */
}

/* ========== 28. If Statements ========== */

void test_if(int x) {
    if (x > 0) {
        x = x + 1;
    }

    if (x < 0)
        x = -x;

    if (x == 0) {
        x = 1;
    } else {
        x = 2;
    }

    if (x == 1) {
        x = 10;
    } else if (x == 2) {
        x = 20;
    } else if (x == 3) {
        x = 30;
    } else {
        x = 0;
    }

    /* Nested if */
    if (x > 0) {
        if (x > 10) {
            x = 100;
        }
    }
}

/* ========== 29. Switch Statements ========== */

void test_switch(int x) {
    switch (x) {
    case 1:
        x = 10;
        break;
    case 2:
        x = 20;
        break;
    case 3:
    case 4:
        x = 34;
        break;
    default:
        x = 0;
        break;
    }

    /* Without breaks (fallthrough) */
    switch (x) {
    case 1:
        x++;
    case 2:
        x++;
    case 3:
        x++;
        break;
    }
}

/* ========== 30. While Loops ========== */

void test_while(void) {
    int i = 0;

    while (i < 10) {
        i++;
    }

    while (1) {
        if (i > 100) break;
        i++;
    }

    /* Empty body */
    while (i-- > 0)
        ;
}

/* ========== 31. Do-While Loops ========== */

void test_do_while(void) {
    int i = 0;

    do {
        i++;
    } while (i < 10);

    do
        i++;
    while (i < 20);
}

/* ========== 32. For Loops ========== */

void test_for(void) {
    int i;

    for (i = 0; i < 10; i++) {
        /* body */
    }

    /* Empty parts */
    for (;;) {
        break;
    }

    for (i = 0; ; i++) {
        if (i >= 10) break;
    }

    for (i = 10; i > 0; ) {
        i--;
    }

    /* Declaration in init (C99) */
    for (int j = 0; j < 5; j++) {
        /* body */
    }

    /* Multiple expressions */
    int a, b;
    for (a = 0, b = 10; a < b; a++, b--) {
        /* body */
    }
}

/* ========== 33. Break and Continue ========== */

void test_break_continue(void) {
    int i;

    for (i = 0; i < 100; i++) {
        if (i == 50) break;
        if (i % 2 == 0) continue;
        /* process odd numbers only until 50 */
    }

    while (1) {
        i++;
        if (i > 200) break;
        if (i < 150) continue;
    }
}

/* ========== 34. Goto and Labels ========== */

void test_goto(void) {
    int i = 0;

start:
    i++;
    if (i < 10) goto start;

    /* Forward goto */
    if (i == 10) goto end;
    i = 100;

end:
    return;
}

/* ========== 35. Return Statements ========== */

int test_return_value(int x) {
    if (x < 0) return -1;
    if (x == 0) return 0;
    return 1;
}

void test_return_void(void) {
    return;
}

/* ========== 36. Complex Expressions ========== */

void test_complex_expressions(void) {
    int a = 1, b = 2, c = 3, d = 4;
    int result;

    /* Operator precedence */
    result = a + b * c;
    result = (a + b) * c;
    result = a + b * c / d;
    result = a << 2 + 1;
    result = (a << 2) + 1;

    /* Complex conditionals */
    result = (a > 0 && b > 0) || (c < 0 && d < 0);
    result = a > 0 ? b > 0 ? 1 : 2 : c > 0 ? 3 : 4;

    /* Mixed types */
    double f = (double)a / b + c * 1.5;
}

/* ========== 37. Nested Structures ========== */

struct outer {
    int value;
    struct {
        int inner_val;
        struct {
            int deep_val;
        } deep;
    } inner;
};

void test_nested_struct(void) {
    struct outer o;
    o.value = 1;
    o.inner.inner_val = 2;
    o.inner.deep.deep_val = 3;
}

/* ========== 38. Arrays of Structures ========== */

struct record {
    int id;
    char name[32];
    float value;
};

struct record records[100];

void test_struct_arrays(void) {
    records[0].id = 1;
    records[0].value = 1.5f;

    struct record *rp = &records[5];
    rp->id = 6;
}

/* ========== 39. Function Pointer Usage ========== */

int add_func(int a, int b) { return a + b; }
int sub_func(int a, int b) { return a - b; }

void test_function_pointers(void) {
    int (*op)(int, int);

    op = add_func;
    int result1 = op(5, 3);

    op = sub_func;
    int result2 = op(5, 3);

    /* Array of function pointers */
    int (*ops[2])(int, int) = { add_func, sub_func };
    int result3 = ops[0](10, 5);
    int result4 = ops[1](10, 5);
}

/* ========== 40. Inline Functions (C99) ========== */

inline int square(int x) {
    return x * x;
}

inline int max_inline(int a, int b) {
    return a > b ? a : b;
}

/* ========== 41. _Bool Type (C99) ========== */

_Bool bool_var = 1;
_Bool test_bool_type(int x) {
    _Bool result = x > 0;
    return result;
}

/* ========== 42. Restrict Qualifier (C99) ========== */

void copy_array(int *restrict dest, const int *restrict src, int n) {
    for (int i = 0; i < n; i++) {
        dest[i] = src[i];
    }
}

/* ========== 43. Mixed Declarations and Code (C99) ========== */

void test_mixed_decl(int n) {
    int sum = 0;
    for (int i = 0; i < n; i++) {
        sum += i;
    }

    int average = sum / n;  /* Declaration after statement */

    if (average > 10) {
        int local = average * 2;
        sum = local;
    }
}

/* ========== 44. Empty Statements ========== */

void test_empty_statements(void) {
    ;
    ;;
    if (1) ;
    while (0) ;
    for (;;) break;
}

/* ========== 45. Complex Declarations ========== */

/* Array of pointers */
int *arr_of_ptrs[10];

/* Pointer to array */
int (*ptr_to_arr)[10];

/* Function returning pointer */
int *func_ret_ptr(void);

/* Pointer to function */
int (*ptr_to_func)(int);

/* Function returning pointer to function */
int (*(*func_ret_func_ptr)(int))(double);

/* Array of pointers to functions */
int (*func_ptr_arr[5])(int, int);

/* ========== 46. Digraphs (C99 Alternative Tokens) ========== */

/* <% and %> are alternative tokens for { and } */
/* <: and :> are alternative tokens for [ and ] */
int digraph_array<:10:> = <%0, 1, 2, 3, 4, 5, 6, 7, 8, 9%>;

void test_digraphs(void) <%
    int arr<:5:>;
    arr<:0:> = 1;
    arr<:1:> = 2;
    if (arr<:0:> > 0) <%
        arr<:2:> = 3;
    %>
%>

/* ========== 47. Universal Character Names (C99) ========== */

/*
 * C99 6.4.3: UCN restrictions:
 * - Cannot specify characters < 00A0 except $ (0024), @ (0040), ` (0060)
 * - Cannot specify D800-DFFF (surrogates)
 * - Basic source characters cannot be represented via UCN
 */

/* UCN in identifiers - must use non-ASCII characters */
int caf\u00E9 = 1;                        /* identifier with accented e (é) */
int \u03C0 = 314;                         /* Greek pi as identifier */
int var\u00F1o = 5;                       /* Spanish ñ */

/* UCN in string literals */
char *ucn_str1 = "Copyright \u00A9 2024"; /* copyright symbol © */
char *ucn_str2 = "Euro: \u20AC";          /* euro sign € */
char *ucn_str3 = "Greek: \u03B1\u03B2";   /* alpha beta αβ */

/* 8-digit UCN form in strings */
char *ucn_str4 = "\U0001F600";            /* emoji (grinning face) */
char *ucn_str5 = "\U000000A9";            /* copyright via 8-digit form */

/* ========== Main Function ========== */

int main(int argc, char *argv[]) {
    /* Call all test functions */
    test_arithmetic();
    test_bitwise();
    test_comparison();
    test_logical();
    test_assignment();
    test_ternary();
    test_comma();
    test_sizeof();
    test_casts();
    test_pointers();
    test_subscripts();
    test_member_access();
    test_compound_literals();
    test_if(5);
    test_switch(2);
    test_while();
    test_do_while();
    test_for();
    test_break_continue();
    test_goto();
    test_return_void();
    test_complex_expressions();
    test_nested_struct();
    test_struct_arrays();
    test_function_pointers();
    test_mixed_decl(10);
    test_empty_statements();

    return 0;
}
