/* Typedef declarations, casts, sizeof, tag/member namespaces, and shadowing. */

typedef int MyInt;
typedef const MyInt *MyIntPtr;

typedef struct Box Box;
struct Box {
    MyInt Box;
    MyInt width;
};

/* C99 6.7.5.3p11: in parameter lists, `int (MyInt)` is a function param. */
void take_fn(int (MyInt));

MyInt use_typedefs(MyInt x) {
    Box b = { .Box = x, .width = (MyInt)sizeof(MyInt) };
    MyIntPtr p = &b.width;
    return b.Box + *p;
}

int shadow_in_block(void) {
    MyInt outer = 1;
    {
        int MyInt = 41;
        MyInt += outer;
        return MyInt;
    }
}

int shadow_in_param(int MyInt) {
    return MyInt + 1;
}

/* Outer MyInt typedef is restored after leaving inner scopes. */
MyInt after_shadow = 42;
