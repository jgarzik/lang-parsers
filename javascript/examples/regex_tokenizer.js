/*
 * regex_tokenizer.js - Demonstrates InputElementDiv vs. InputElementRegExp,
 * labeled loops, switch/case/default, and Automatic Semicolon Insertion.
 */

function tokenize(src) {
    var tokens = []
    var pos = 0

    scan:
    while (pos < src.length) {
        var rest = src.slice(pos)
        var m = /^[0-9]+/.exec(rest)
        if (m) {
            tokens.push({ kind: "num", text: m[0] })
            pos += m[0].length
            continue scan
        }
        switch (rest.charAt(0)) {
        case " ":
        case "\t":
        case "\n":
            pos++
            break
        default:
            tokens.push({ kind: "sym", text: rest.charAt(0) })
            pos++
            break
        }
    }

    return tokens
}

function ratio(a, b) {
    if (b === 0)
        return 0
    else
        return a / b
}

{ var _tmp = 1; } /=/g.test("=")
