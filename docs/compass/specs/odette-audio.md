# odette audio

## odette-audio-processed-only

Desktop applications on odette reach the built-in speakers and microphone only through our processing. If a processing plugin is missing, the device disappears; it never falls back to unprocessed sound. Programs that open ALSA directly bypass the processing.

## odette-audio-speech-microphone

The built-in microphone is made for speech. It removes other sounds, such as fans and typing, and adjusts the level automatically, so it does not suit recording music or a room. Both channels carry the same signal.

## odette-audio-no-echo-cancellation

The built-in microphone has no echo cancellation: we have no speaker signal that was validated as a reference for it. Applications that need echo cancellation must do it themselves.
