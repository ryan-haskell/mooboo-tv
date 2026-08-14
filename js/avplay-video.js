const RASPBERRY_PI_URL = 'http://192.168.1.69:4001'

class AvplayVideo extends HTMLElement {
    constructor() {
        super();
        this._path = null;
        this._playing = false;
        this._isPrepared = false;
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

    // --- Custom Element Lifecycle ---

    connectedCallback() {
        this._injectNativeObject();
    }

    disconnectedCallback() {
        this._stop();
    }

    // --- Internal Operations ---

    _setupStyles() {
        
    }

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

    // Emits the exact data payload required by the Elm decoder
    _emitState(payload) {
        this.dispatchEvent(new CustomEvent('avplaystatuschange', { 
            detail: payload, 
            bubbles: true, 
            composed: true 
        }));
    }

    _handlePathChange() {
        if (!this._path) return;
        
        try {
            if (this._isPrepared) {
                this._stop();
            }

            this._emitState({ type: "Loading", value: { type: "Connecting" } });
            window.webapis.avplay.open(RASPBERRY_PI_URL + this._path);
            window.webapis.avplay.setDisplayRect(0, 0, 1920, 1080);

            window.webapis.avplay.setListener({
                onbufferingstart: () => {
                    this._emitState({ type: "Loading", value: { type: "Buffering" } });
                },
                onbufferingcomplete: () => {
                    if (this._playing) {
                        this._emitState({ type: "Success", value: { type: "Playing" } });
                    } else {
                        this._emitState({ type: "Success", value: { type: "Paused" } });
                    }
                },
                oncurrentplaytime: (time) => {
                    // Left empty as it is handled outside the requested type map
                },
                onstreamcompleted: () => {
                    this._playing = false;
                    this._stop();
                    this._emitState({ type: "Success", value: { type: "Paused" } });
                },
                onerror: (err) => {
                    this._playing = false;
                    this._emitState({ 
                        type: "Failure", 
                        value: { type: "PlayerError", value: `${err}` } 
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
        // Optimistic State Update: Instantly notify Elm of the state change.
        // This stops Elm from queueing up an opposite "correction" message.
        this._emitState({ 
            type: "Success", 
            value: { type: this._playing ? "Playing" : "Paused" } 
        });

        if (!this._isPrepared) return;

        if (this._playing) {
            this._play();
        } else {
            this._pause();
        }
    }

    _play() {
        try {
            window.webapis.avplay.play();
        } catch (e) {
            this._emitState({ 
                type: "Failure", 
                value: { type: "UnexpectedCrash", value: e.message } 
            });
        }
    }

    _pause() {
        try {
            window.webapis.avplay.pause();
        } catch (e) {
            this._emitState({ 
                type: "Failure", 
                value: { type: "UnexpectedCrash", value: e.message } 
            });
        }
    }

    _stop() {
        try {
            window.webapis.avplay.stop();
        } catch(e) {}
        this._isPrepared = false;
    }
}

customElements.define('avplay-video', AvplayVideo);
