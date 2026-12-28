# rtkit

## rtkit-realtime-limit

rtkit gives a process real-time scheduling only if its `RLIMIT_RTTIME` is at most 200 ms. When a real-time thread runs that long without sleeping, the kernel kills the process with SIGKILL and by default logs nothing. PipeWire and WirePlumber run audio filters in such threads, so a filter that keeps missing its deadline takes the whole process down.

- Context: 2026-12-26; rtkit 0.14, Linux 7.4.0, PipeWire 1.6.12, WirePlumber 0.5.21
- Evidence: a test program with rtkit's limits ran odette's speaker filter on a tone followed by silence and was killed by signal 9 after 1.24 s; the same filter without subnormal values survived
- Probe: `busctl get-property org.freedesktop.RealtimeKit1 /org/freedesktop/RealtimeKit1 org.freedesktop.RealtimeKit1 RTTimeUSecMax`
