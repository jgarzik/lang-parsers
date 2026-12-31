/* RegExp goal after block/fn, /= regex, IdentifierName keywords, Unicode IDs */

function dummy() {} /abc/gi.test("ABC");

{ var x = 1; } /def/m.test("def");

if (true) /=foo/.test("=foo");

var obj = {
    class: 1,
    if: 2,
    null: 3,
    default: 4,
    get "quoted"() { return 1; },
    set 0(v) { this.v = v; },
    get default() { return 4; }
};

var a = obj.default;
var b = obj.class;
var c = obj.catch();

var café = 1;
var if\u0031 = 2;
var s = "\0abc\u03B1";
