/*
 * matrix_vla.c - C99 variable-length arrays, restrict pointers, static
 * array parameter bounds, inline helpers, and _Bool.
 */

typedef unsigned long size_t;

static inline double dot_product(size_t n,
                                 const double a[static restrict n],
                                 const double b[static restrict n]) {
    double acc = 0.0;
    for (size_t i = 0; i < n; i++) {
        acc += a[i] * b[i];
    }
    return acc;
}

void mat_mul(size_t m, size_t k, size_t n,
             const double lhs[m][k],
             const double rhs[k][n],
             double out[m][n]) {
    for (size_t i = 0; i < m; i++) {
        for (size_t j = 0; j < n; j++) {
            double sum = 0.0;
            for (size_t p = 0; p < k; p++) {
                sum += lhs[i][p] * rhs[p][j];
            }
            out[i][j] = sum;
        }
    }
}

_Bool is_identity(size_t n, const double mat[n][n]) {
    for (size_t i = 0; i < n; i++) {
        for (size_t j = 0; j < n; j++) {
            double expected = (i == j) ? 1.0 : 0.0;
            if (mat[i][j] != expected) {
                return 0;
            }
        }
    }
    return 1;
}
