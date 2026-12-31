/* Multi-line constructs, ASI edge cases, restricted productions, same-line fns */

function f() {} function g() {}

if (a)
    b()
else
    c()

while (a)
    b()

for (var i = 0; i < 3; i++)
    b()

try {
    foo(
        1,
        2
    )
}
catch (e) {
    var xs = [
        1,
        2,
        3
    ]
}
finally {
    lbl: {
        var z = 1
    }
}

function retAsi() {
    return
    (1 + 2)
}

var p = 1
var q = 2
p
++q

do {
    p++
} while (p < 3)
q = 4
