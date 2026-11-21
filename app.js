export function start ({ Main, flags }) {
  let app = Main.init({
    node: document.getElementById('app'),
    flags: {
      ...flags,
      window: {
          width: window.innerWidth,
          height: window.innerHeight
      }
    }
  })

  // 2. Key Code Mapping Table matching Elm's RemoteKey Union
  const KEY_MAP = {
      10009: "Back",
      13:    "Select",
      38:    "Up",
      40:    "Down",
      37:    "Left",
      39:    "Right",
      415:   "Play",
      19:    "Pause",
      417:   "FastForward",
      412:   "Rewind"
  };

  // 3. Register Multimedia keys into Tizen OS so the TV passes them to your app
  if (window.tizen && window.tizen.tvinputdevice) {
      try {
          const mandatoryKeys = ["MediaPlay", "MediaPause", "MediaFastForward", "MediaRewind"];
          mandatoryKeys.forEach(key => {
              window.tizen.tvinputdevice.registerKey(key);
          });
      } catch (e) {
          console.warn("Tizen tvinputdevice registration skipped or unavailable:", e.message);
      }
  }

  // 4. Global Keyboard Listener sending cleanly structured data down the port pipeline
  window.addEventListener('keydown', function(event) {
      const keyString = KEY_MAP[event.keyCode];

      if (keyString && app.ports && app.ports.remoteKeyReceiver) {
          // Prevent default browser reactions (e.g. Back button closing the browser implicitly)
          event.preventDefault();
          
          // Push string to Elm port subscription
          app.ports.remoteKeyReceiver.send(keyString);
      }
  });
}