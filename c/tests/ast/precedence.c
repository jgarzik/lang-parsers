int f(int a, int b, int c) {
    a = b = a + b * c;
    return ++a + b++;
}
