# odette audio

## odette-audio-processed-only

Desktop applications on odette reach the built-in speakers and microphone only through our processing. If a processing plugin is missing, the device disappears; it never falls back to unprocessed sound. Programs that open ALSA directly bypass the processing.

## odette-audio-no-echo-cancellation

The built-in microphone has noise suppression and automatic gain, but no echo cancellation: we have no speaker signal that was validated as a reference for it. Applications that need echo cancellation must do it themselves.
