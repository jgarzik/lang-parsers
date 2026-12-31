#line 1 "literals_and_escapes.c"
/* Literals, escapes, UCNs, hex floats, line splicing, and // comments. */

// Single-line comment with \
   explicit line continuation across two lines.

int literals_test(void) {
    unsigned long long big = 18446744073709551615ULL;
    double hex_f = 0x1.fp+3;
    const char *joined = "hello " "world\n\t\x41\101";
    int wide_ch = L'\u03B1';
    const char *ucn_s = "\u03B1\U0001F600";
    int \u03B1 = 7;
    int spliced = 1 + \
                  2;
    return (int)big + (int)hex_f + wide_ch + \u03B1 + spliced +
           (joined[0] != 0) + (ucn_s[0] != 0);
}
