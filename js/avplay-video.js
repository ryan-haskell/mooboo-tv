const RASPBERRY_PI_URL = 'http://192.168.0.69:4001';

class AvplayVideo extends HTMLElement {
    constructor() {
        super();
        this._path = null;
        this._playing = false;
        this._isPrepared = false;
        this._seekJumpInterval = 10000; // 10 seconds
    }

    // --- JavaScript Property Getters and Setters ---

    get ["avplay.path"]() {
        return this._path;
    }

    set ["avplay.path"](value) {
        if (this._path !== value) {
            this._path = value;
            this._handlePathChange();
        }
    }

    get ["avplay.playing"]() {
        return this._playing;
    }

    set ["avplay.playing"](value) {
        const boolValue = !!value; 
        if (this._playing !== boolValue) {
            this._playing = boolValue;
            this._handlePlayingChange();
        }
    }

    set ["avplay.seekAction"](action) {
        if (!action) return;
        this._handleSeekAction(action);
    }

    // --- Custom Element Lifecycle ---

    connectedCallback() {
        this._injectNativeObject();
    }

    disconnectedCallback() {
        this._stop();
    }

    // --- Internal Operations ---

    _injectNativeObject() {
        if (!document.getElementById("avplay-object")) {
            const objElem = document.createElement('object');
            objElem.id = "avplay-object";
            objElem.type = 'application/avplayer';
            objElem.style.position = 'fixed';
            objElem.style.zIndex = '1';
            objElem.style.top = '0';
            objElem.style.left = '0';
            objElem.style.width = '1920px';
            objElem.style.height = '1080px';
            this.appendChild(objElem);
        }
    }

    // Helper to safely read time tracking bounds based on active state parameters
    _getMetrics() {
        let currentTime = 0;
        let duration = 0;
        try {
            const state = window.webapis.avplay.getState();
            if (state === "PLAYING" || state === "PAUSED") {
                currentTime = window.webapis.avplay.getCurrentTime();
                duration = window.webapis.avplay.getDuration();
            }
        } catch (e) {
            console.warn("Timeline metrics extraction rejected:", e.message);
        }
        return { currentTime, duration };
    }

    // Emits structured tag unions and attaches playback metrics
    _emitState(payload) {
        if (payload.type === "Success") {
            const metrics = this._getMetrics();
            payload.value = {
                type: payload.value.type,
                currentTime: metrics.currentTime,
                duration: metrics.duration
            };
        }

        this.dispatchEvent(new CustomEvent('avplaystatuschange', { 
            detail: payload, 
            bubbles: true, 
            composed: true 
        }));
    }

    _handlePathChange() {
        if (!this._path) return;
        
        try {
            this._stop(); // Fully wind down previous context to clear execution layers safely

            this._emitState({ type: "Loading", value: { type: "Connecting" } });
            
            // Build absolute stream destination URL
            const fullUrl = this._path.startsWith('http') ? this._path : (RASPBERRY_PI_URL + this._path);
            window.webapis.avplay.open(fullUrl);
            window.webapis.avplay.setDisplayRect(0, 0, 1920, 1080);

            window.webapis.avplay.setListener({
                onbufferingstart: () => {
                    this._emitState({ type: "Loading", value: { type: "Buffering" } });
                },
                onbufferingcomplete: () => {
                    this._emitState({ 
                        type: "Success", 
                        value: { type: this._playing ? "Playing" : "Paused" } 
                    });
                },
                oncurrentplaytime: (time) => {
                    this._emitState({ 
                        type: "Success", 
                        value: { type: this._playing ? "Playing" : "Paused" } 
                    });
                },
                onstreamcompleted: () => {
                    this._playing = false;
                    this._isPrepared = false; // Tizen collapses the playback buffer pipeline upon completion
                    try {
                        window.webapis.avplay.stop();
                    } catch(e) {}
                    this._emitState({ type: "Success", value: { type: "Paused" } });
                },
                onerror: (err) => {
                    this._playing = false;
                    const errorMsg = err && err.name ? `${err.name}: ${err.message}` : String(err);
                    this._emitState({ 
                        type: "Failure", 
                        value: { type: "PlayerError", value: errorMsg } 
                    });
                }
            });

            window.webapis.avplay.prepareAsync(() => {
                this._isPrepared = true;
                if (this._playing) {
                    this._play();
                } else {
                    this._emitState({ type: "Success", value: { type: "Paused" } });
                }
            }, (err) => {
                this._playing = false;
                this._emitState({ 
                    type: "Failure", 
                    value: { type: "PreparationFailed", value: JSON.stringify(err) } 
                });
            });

        } catch (e) {
            this._playing = false;
            this._emitState({ 
                type: "Failure", 
                value: { type: "UnexpectedCrash", value: e.message } 
            });
        }
    }

    _handlePlayingChange() {
        this._emitState({ 
            type: "Success", 
            value: { type: this._playing ? "Playing" : "Paused" } 
        });

        const state = window.webapis.avplay.getState();
        if (state === "NONE" || state === "IDLE") {
            // If the movie completed, re-trigger path setup to rebuild hardware pathways
            if (this._playing) {
                this._handlePathChange();
            }
            return;
        }

        if (this._playing) {
            this._play();
        } else {
            this._pause();
        }
    }

    _play() {
        try {
            const state = window.webapis.avplay.getState();
            if (state === "NONE" || state === "IDLE") {
                this._handlePathChange();
                return;
            }

            // Play is only valid from PAUSED or READY states
            if (state === "PAUSED" || state === "READY") {
                window.webapis.avplay.play();
                this._emitState({ type: "Success", value: { type: "Playing" } });
            }
        } catch (e) {
            this._emitState({ 
                type: "Failure", 
                value: { type: "UnexpectedCrash", value: e.message } 
            });
        }
    }

    _pause() {
        try {
            const state = window.webapis.avplay.getState();
            // Pause is only valid when the player is actively rendering frames
            if (state === "PLAYING") {
                window.webapis.avplay.pause();
                this._emitState({ type: "Success", value: { type: "Paused" } });
            }
        } catch (e) {
            this._emitState({ 
                type: "Failure", 
                value: { type: "UnexpectedCrash", value: e.message } 
            });
        }
    }

    _handleSeekAction(action) {
        try {
            const state = window.webapis.avplay.getState();
            if (state !== "PLAYING" && state !== "PAUSED") return;

            const currentTime = window.webapis.avplay.getCurrentTime();
            let targetTime = currentTime;

            if (action === "FORWARD") {
                targetTime += this._seekJumpInterval;
            } else if (action === "REWIND") {
                targetTime -= this._seekJumpInterval;
                if (targetTime < 0) targetTime = 0;
            } else {
                return;
            }

            this._emitState({ type: "Loading", value: { type: "Buffering" } });
            
            window.webapis.avplay.jumpTo(targetTime, () => {
                this._emitState({ type: "Success", value: { type: this._playing ? "Playing" : "Paused" } });
            }, (err) => {
                this._emitState({ type: "Failure", value: { type: "PlayerError", value: `Seek Failed: ${err.name || err}` } });
            });

        } catch (e) {
            this._emitState({ 
                type: "Failure", 
                value: { type: "UnexpectedCrash", value: e.message } 
            });
        }
    }

    _stop() {
        try {
            const state = window.webapis.avplay.getState();
            if (state !== "NONE" && state !== "IDLE") {
                window.webapis.avplay.stop();
            }
        } catch(e) {}
        this._isPrepared = false;
    }
}

customElements.define('avplay-video', AvplayVideo);
