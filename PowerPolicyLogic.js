// Pure transition logic; profiles are passed in so this also runs in fixtures.
function initial() {
    return { episode: false, automatic: false, previous: null, pending: null };
}

function step(state, input) {
    var s = Object.assign({}, state);
    var request = null;
    // Match the actual asynchronous acknowledgement, not a single event-loop turn.
    if (s.pending !== null && input.profile === s.pending) s.pending = null;
    else if (input.profileChanged) {
        s.pending = null;
        s.automatic = false;
    }

    var enabled = input.enabled;
    var recovered = input.ready && (!input.onBattery || input.percentage >= 0.20);
    if (!enabled || recovered) {
        if (s.automatic && (input.profile === input.saver || s.pending === input.saver)) {
            request = s.previous;
            s.pending = request;
        }
        s.automatic = false;
        s.episode = false;
    } else if (input.ready && input.onBattery && input.percentage <= 0.15 && !s.episode) {
        s.episode = true;
        s.previous = input.profile;
        if (input.profile !== input.saver) {
            s.automatic = true;
            request = input.saver;
            s.pending = request;
        }
    }
    return { state: s, request: request };
}
