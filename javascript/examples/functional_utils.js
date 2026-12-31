/*
 * functional_utils.js - Demonstrates ES5.1 higher-order functions, IIFEs,
 * for-in / ExpressionNoIn, and IdentifierName keyword properties.
 */

var Utils = (function () {
    function map(arr, fn) {
        var out = [];
        for (var i = 0; i < arr.length; i++) {
            out.push(fn(arr[i], i));
        }
        return out;
    }

    function keys(obj) {
        var result = [];
        for (var k in obj) {
            if (obj.hasOwnProperty(k)) {
                result.push(k);
            }
        }
        return result;
    }

    return {
        map: map,
        keys: keys,
        default: map,
        class: "Utils"
    };
})();

var doubled = Utils.default([1, 2, 3], function (x) {
    return x * 2;
});
