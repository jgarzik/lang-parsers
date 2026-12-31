/*
 * quicksort.c - Generic in-place quicksort demonstrating function-pointer
 * typedefs, pointers, recursion, and C99 compound statements.
 */

typedef int (*CmpFn)(int a, int b);

static void swap_int(int *a, int *b) {
    int tmp = *a;
    *a = *b;
    *b = tmp;
}

static int partition(int *arr, int lo, int hi, CmpFn cmp) {
    int pivot = arr[hi];
    int i = lo - 1;
    for (int j = lo; j < hi; j++) {
        if (cmp(arr[j], pivot) <= 0) {
            i++;
            swap_int(&arr[i], &arr[j]);
        }
    }
    swap_int(&arr[i + 1], &arr[hi]);
    return i + 1;
}

void quicksort(int *arr, int lo, int hi, CmpFn cmp) {
    if (lo < hi) {
        int p = partition(arr, lo, hi, cmp);
        quicksort(arr, lo, p - 1, cmp);
        quicksort(arr, p + 1, hi, cmp);
    }
}

static int cmp_asc(int a, int b) {
    return (a > b) - (a < b);
}

int sort_demo(void) {
    int data[] = { 9, 3, 7, 1, 5, 2, 8, 4, 6 };
    int count = (int)(sizeof(data) / sizeof(data[0]));
    quicksort(data, 0, count - 1, cmp_asc);
    return data[0];
}
