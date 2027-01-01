/* System speech processing for Redrix. SPDX-License-Identifier: BSD-3-Clause */
#include <ladspa.h>
#include <modules/audio_processing/include/audio_processing.h>
#include <plugin_processor.h>
#include <xmmintrin.h>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <memory>

// ChromeOS's own noise cancellation. It removes typing, which WebRTC's leaves.
// It is closed, and a crash in it stops all sound, because it runs inside
// WirePlumber. Style transfer, ChromeOS's second step, is left out: it removes
// no noise and drops everything above 12 kHz. Our gain comes after the library,
// because ChromeOS's order clips loud speech. Compare with ChromeOS only while
// Studio-style mic is turned on there.
extern "C" status plugin_processor_create_nc(plugin_processor **out,
                                             const plugin_processor_config *config);

namespace {
constexpr unsigned rate = 48000;
constexpr unsigned block = rate / 100;
constexpr float sensitivity_gain_db = 20.0f;
constexpr float output_noise_ceiling_dbfs = -50.0f;
enum Port { InputLeft, InputRight, OutputLeft, OutputRight, VolumeLeft,
            VolumeRight, Latency, PortCount };

// Flush subnormal values to zero, as CRAS does. They are slow, and the kernel
// kills a real-time thread that runs too long. @compass rtkit-realtime-limit
class FlushSubnormals {
  const unsigned host_mxcsr = _mm_getcsr();

public:
  FlushSubnormals() { _mm_setcsr(host_mxcsr | 0x8040); }
  ~FlushSubnormals() { _mm_setcsr(host_mxcsr); }
};

struct DestroyProcessor {
  void operator()(plugin_processor *processor) const {
    processor->ops->destroy(processor);
  }
};

struct Microphone {
  std::unique_ptr<plugin_processor, DestroyProcessor> noise_cancellation;
  rtc::scoped_refptr<webrtc::AudioProcessing> apm;
  std::array<float *, PortCount> ports{};
  std::array<float, block> input{}, output{};
  std::array<float, 2> percent{-1, -1}, gain{};
  unsigned offset = 0;
  bool active = false;

  Microphone() : apm(webrtc::AudioProcessingBuilder().Create()) {
    if (!apm) return;
    webrtc::AudioProcessing::Config config;
    config.echo_canceller.enabled = false; // No validated speaker reference.
    config.high_pass_filter.enabled = true;
    // WebRTC's capture pre-gain hard-clips. Apply sensitivity compensation
    // inside AGC2, immediately before its limiter.
    config.gain_controller1.enabled = false;
    config.gain_controller2.enabled = true;
    config.gain_controller2.adaptive_digital.enabled = true;
    config.gain_controller2.adaptive_digital.initial_gain_db = 0;
    config.gain_controller2.adaptive_digital.max_gain_db = 30;
    config.gain_controller2.fixed_digital.gain_db = sensitivity_gain_db;
    // AGC2's noise ceiling is evaluated before the fixed +20 dB stage.
    config.gain_controller2.adaptive_digital.max_output_noise_level_dbfs =
        output_noise_ceiling_dbfs - sensitivity_gain_db;
    apm->ApplyConfig(config);
  }

  bool initialize() {
    const plugin_processor_config config = {1, block, rate, false};
    plugin_processor *created = nullptr;
    if (plugin_processor_create_nc(&created, &config) != StatusOk) return false;
    noise_cancellation.reset(created);
    const webrtc::StreamConfig mono(rate, 1);
    const webrtc::ProcessingConfig format = {{mono, mono, mono, mono}};
    return apm && apm->Initialize(format) == webrtc::AudioProcessing::kNoError;
  }

  bool process() {
    const multi_slice noisy = {1, block, {input.data()}};
    multi_slice clean = {};
    if (noise_cancellation->ops->run(noise_cancellation.get(), &noisy, &clean) !=
        StatusOk)
      return false;
    const webrtc::StreamConfig mono(rate, 1);
    float *result = output.data();
    return apm->ProcessStream(clean.data, mono, mono, &result) ==
           webrtc::AudioProcessing::kNoError;
  }
};

LADSPA_Handle instantiate(const LADSPA_Descriptor *, unsigned long sample_rate) {
  if (sample_rate != rate) return nullptr;
  try {
    auto mic = std::make_unique<Microphone>();
    if (!mic->initialize()) return nullptr;
    return mic.release();
  } catch (...) {
    return nullptr;
  }
}

void connect(LADSPA_Handle handle, unsigned long port, LADSPA_Data *data) {
  if (port < PortCount) static_cast<Microphone *>(handle)->ports[port] = data;
}

void activate(LADSPA_Handle handle) {
  auto &mic = *static_cast<Microphone *>(handle);
  mic.input = {};
  mic.output = {};
  mic.offset = 0;
  mic.percent = {-1, -1};
  mic.active = mic.initialize();
  if (!mic.active) std::fputs("Redrix microphone: initialization failed\n", stderr);
  // Reports the adapter's fixed buffering, not the processors' internal delay.
  if (mic.ports[Latency]) *mic.ports[Latency] = block;
}

void deactivate(LADSPA_Handle handle) {
  static_cast<Microphone *>(handle)->active = false;
}

void run(LADSPA_Handle handle, unsigned long frames) {
  const FlushSubnormals flush;
  auto &mic = *static_cast<Microphone *>(handle);
  if (mic.ports[Latency]) *mic.ports[Latency] = block;
  for (unsigned channel = 0; channel < 2; ++channel) {
    float value = mic.ports[VolumeLeft + channel]
                      ? *mic.ports[VolumeLeft + channel] : 0;
    value = std::isfinite(value) ? std::clamp(value, 0.0f, 100.0f) : 0;
    if (value != mic.percent[channel]) {
      mic.percent[channel] = value;
      // Preserve the 20 dB interval from 50% to 100%, but never boost APM's
      // limited output. Post-APM attenuation cannot be undone by AGC.
      mic.gain[channel] = value > 0 ? std::pow(10.0f, 0.02f * (value - 100)) : 0;
    }
  }
  if (!mic.active || !mic.ports[InputLeft]) {
    for (unsigned channel = 0; channel < 2; ++channel)
      if (mic.ports[OutputLeft + channel])
        std::fill_n(mic.ports[OutputLeft + channel], frames, 0.0f);
    return;
  }
  for (unsigned long frame = 0; frame < frames; ++frame) {
    // The noise model takes one channel; like ChromeOS, give it the first.
    // Read it before writing either output: supports in-place hosts.
    mic.input[mic.offset] = mic.ports[InputLeft][frame];
    for (unsigned channel = 0; channel < 2; ++channel)
      if (mic.ports[OutputLeft + channel])
        mic.ports[OutputLeft + channel][frame] =
            mic.output[mic.offset] * mic.gain[channel];
    if (++mic.offset == block) {
      mic.offset = 0;
      if (!mic.process()) {
        std::fputs("Redrix microphone: processing failed\n", stderr);
        mic.active = false;
        mic.output = {};
        for (unsigned channel = 0; channel < 2; ++channel)
          if (mic.ports[OutputLeft + channel])
            std::fill_n(mic.ports[OutputLeft + channel] + frame + 1,
                        frames - frame - 1, 0.0f);
        return;
      }
    }
  }
}

void cleanup(LADSPA_Handle handle) { delete static_cast<Microphone *>(handle); }

const LADSPA_PortDescriptor port_descriptors[] = {
    LADSPA_PORT_INPUT | LADSPA_PORT_AUDIO, LADSPA_PORT_INPUT | LADSPA_PORT_AUDIO,
    LADSPA_PORT_OUTPUT | LADSPA_PORT_AUDIO, LADSPA_PORT_OUTPUT | LADSPA_PORT_AUDIO,
    LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL, LADSPA_PORT_INPUT | LADSPA_PORT_CONTROL,
    LADSPA_PORT_OUTPUT | LADSPA_PORT_CONTROL};
const char *port_names[] = {"Input Left", "Input Right", "Output Left", "Output Right",
                            "Volume Left", "Volume Right", "latency"};
const LADSPA_PortRangeHint port_hints[] = {
    {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE, 0, 100},
    {LADSPA_HINT_BOUNDED_BELOW | LADSPA_HINT_BOUNDED_ABOVE, 0, 100},
    {LADSPA_HINT_BOUNDED_BELOW, 0, 0}};

const LADSPA_Descriptor descriptor = {
    0x72647b, "redrix_mic_apm", 0, "Redrix system speech APM",
    "serenitea-pot", "BSD-3-Clause", PortCount, port_descriptors, port_names,
    port_hints, nullptr, instantiate, connect, activate, run, nullptr, nullptr,
    deactivate, cleanup};
} // namespace

extern "C" const LADSPA_Descriptor *redrix_mic_apm_descriptor() {
  return &descriptor;
}
