/*
 * event_emitter.js - ES5.1 prototype-based event emitter demonstrating
 * closures, multi-line calls/arrays, getters, and try/catch/finally.
 */

function EventEmitter() {
    this._listeners = {};
}

EventEmitter.prototype.on = function (event, handler) {
    if (!this._listeners[event]) {
        this._listeners[event] = [];
    }
    this._listeners[event].push(handler);
    return this;
};

EventEmitter.prototype.emit = function (event, payload) {
    var list = this._listeners[event];
    if (!list) {
        return false;
    }
    for (var i = 0; i < list.length; i++) {
        try {
            list[i].call(
                this,
                payload
            );
        } catch (err) {
            this.lastError = err;
        } finally {
            this.dispatchCount = (this.dispatchCount || 0) + 1;
        }
    }
    return true;
};

var config = {
    get default() {
        return "ready";
    },
    set default(val) {
        this._state = val;
    },
    events: [
        "open",
        "data",
        "close"
    ]
};
