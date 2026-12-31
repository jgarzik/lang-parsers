/* K&R definitions, VLA assignment expressions, _Complex, variadics, compound literals. */

struct Pair {
    int x;
    int y;
};

/* K&R old-style function definition (C99 6.9.1) */
int kr_add(a, b)
    int a;
    int b;
{
    return a + b;
}

/* Variadic prototype (C99 6.7.5.3) */
int log_msg(const char *fmt, ...);

/* VLA with assignment expression as size (C99 6.7.5.2) */
int vla_assign(int n) {
    int m = 0;
    int buf[m = n + 1];
    buf[0] = m;
    return buf[0];
}

/* _Complex type specifier (C99 6.7.2) */
double _Complex make_complex(double r) {
    double _Complex z = r;
    return z;
}

/* Compound literals as function arguments and with member access (C99 6.5.2.5) */
int sum_pair(struct Pair p) {
    return p.x + p.y;
}

int compound_literal_uses(void) {
    int a = sum_pair((struct Pair){ .x = 3, .y = 4 });
    int b = ((struct Pair){ 10, 20 }).y;
    return a + b;
}
