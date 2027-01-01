# jahoda after a restart that nobody attends: what its agents need comes back, and the owner joins it.
{
  lib,
  pkgs,
  inputs,
  outputs,
  ...
}:

let
  nixos-lib = import (pkgs.path + "/nixos/lib") { inherit lib; };
  system = pkgs.stdenv.hostPlatform.system;
  fixtures = ../secrets/fixtures;
  password = "sk-test-12345"; # What the fixture decrypts to.

  # Like Microsoft's broker, it is started by D-Bus and ends without a display.
  broker =
    pkgs.writers.writePython3Bin "broker"
      {
        libraries = [ pkgs.python3Packages.dbus-next ];
        flakeIgnore = [ "E501" ];
      }
      ''
        import asyncio
        from dbus_next.aio import MessageBus


        async def main():
            display = await asyncio.create_subprocess_exec(
                "${lib.getExe pkgs.xprop}", "-root", "-spy", stdout=-1
            )
            await display.stdout.readline()
            bus = await MessageBus().connect()
            await bus.request_name("com.microsoft.identity.broker1")
            await display.wait()

        asyncio.run(main())
      '';
  brokerService = pkgs.writeTextDir "share/dbus-1/services/com.microsoft.identity.broker1.service" ''
    [D-BUS Service]
    Name=com.microsoft.identity.broker1
    Exec=${lib.getExe broker}
  '';

  # The client of nixpkgs crashes at the second redirection of a connection, and every login here has
  # two: it frees a certificate that its settings still use.
  freerdp = pkgs.freerdp.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      sed -i '/^\tfree(pem);$/{n;/freerdp_certificate_free(cert);/d}' libfreerdp/core/redirection.c
    '';
  });

  # Stands for a session of an agent: says which one it is and that it works.
  omp = pkgs.writeShellScriptBin "omp" ''
    echo "$*" >> ~/omp.log
    report() { herdr pane "$1" "$HERDR_PANE_ID" --source herdr:omp --agent omp --agent-session-id made-up "''${@:2}"; }
    sleep 3 # Herdr first has to see the process.
    report report-agent-session --seq 1 --session-start-source startup
    [[ -n $* ]] || report report-agent --seq 2 --state working
    while :; do
      if [[ -e ~/finish ]]; then rm ~/finish; report report-agent --seq 3 --state idle; fi
      sleep 1
    done
  '';
in
{
  vmTests.jahoda-restart = nixos-lib.runTest {
    name = "jahoda-restart";
    hostPkgs = pkgs;
    defaults = {
      imports = lib.codgician.nixosModules;
      nixpkgs.pkgs = pkgs;
      _module.args = {
        inherit inputs outputs system;
      };
      codgician.secrets.enable = false;
    };

    nodes.machine =
      { lib, pkgs, ... }:
      {
        imports = [ ../../hosts/nixos/jahoda/agent.nix ];

        virtualisation = {
          cores = 4;
          memorySize = 6144;
        };

        sops = {
          age.sshKeyPaths = [ "${fixtures}/ssh_host_ed25519_key" ];
          secrets.codgi-password = {
            sopsFile = fixtures + "/values/test-api-key";
            format = "binary";
          };
        };
        codgician = {
          services.gnome = {
            enable = true;
            remoteLogin = {
              enable = true;
              user = "codgi";
            };
          };
          system.auto-upgrade.enable = true;
          users.codgi = {
            enable = true;
            passwordSecret = "codgi-password";
          };
        };
        users.users.codgi.hashedPassword = "$y$j9T$xlCptVfDY3qE8feInb2hI0$D/1l12/MryjSjQnp0cHabi1cfw0lgkm2IzC.DeRIAU6";
        home-manager.users.codgi = {
          codgician.codgi = {
            herdr.enable = true;
            zsh.enable = true;
          };
          home.stateVersion = "26.11";
        };

        # The test starts the restart itself, at a time that it sets.
        systemd.timers.nixos-upgrade.enable = lib.mkForce false;
        services.timesyncd.enable = lib.mkForce false;

        services.dbus.packages = [ brokerService ];
        environment.systemPackages = [
          omp
          pkgs.jq
          pkgs.libsecret
          pkgs.netcat
        ];
        system.switch.enable = true;
        system.stateVersion = "26.11";
      };

    nodes.client =
      { pkgs, ... }:
      {
        environment.systemPackages = [
          freerdp
          pkgs.imagemagick
          pkgs.xdotool
          pkgs.xorg-server
        ];
        system.stateVersion = "26.11";
      };

    testScript = ''
      import shlex

      PASSWORD = "${password}"


      def codgi(command):
          return (
              "runuser -u codgi -- env HOME=/home/codgi PATH=/etc/profiles/per-user/codgi/bin:/run/current-system/sw/bin XDG_RUNTIME_DIR=/run/user/1000 "
              "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus sh -c " + shlex.quote(command)
          )


      # The desktops of codgi, as "ID SEAT", with "-" for no seat.
      DESKTOPS = (
          "for s in $(loginctl list-sessions --json=short | jq -r '.[] | select(.user == \"codgi\") | .session'); do "
          "[ \"$(loginctl show-session $s -P Type)\" = wayland ] && [ \"$(loginctl show-session $s -P State)\" != closing ] && "
          "echo $s $(loginctl show-session $s -P Seat | grep . || echo -); done; true"
      )
      BROKER = codgi("busctl --user status com.microsoft.identity.broker1 | sed -n s/^PID=//p | grep .")


      def desktops():
          return machine.succeed(DESKTOPS).split("\n")[:-1]


      def comes_back():
          machine.wait_until_succeeds(f"({DESKTOPS}) | grep -- ' -$'", timeout=180)
          machine.wait_until_succeeds(BROKER, timeout=180)
          machine.wait_until_succeeds(codgi(
              "busctl --user get-property org.freedesktop.secrets /org/freedesktop/secrets/collection/login "
              "org.freedesktop.Secret.Collection Locked | grep -x 'b false'"
          ), timeout=30)
          # Whoever stands in front of the machine has the login screen.
          machine.wait_until_succeeds(
              "loginctl show-session $(loginctl show-seat seat0 -P ActiveSession) -P Class | grep -x greeter"
          )


      machine.start(allow_reboot=True)
      client.start()

      with subtest("the desktop, the keyring and the broker start without a login"):
          comes_back()
          machine.succeed(codgi("printf made-up | timeout 20 secret-tool store --label=token what token"))
          machine.sleep(10)
          machine.screenshot("monitor_after_boot")

      with subtest("a login over RDP joins that desktop"):
          before = desktops()
          broker = machine.succeed(BROKER)
          client.succeed("systemd-run --unit=x Xvfb :1 -screen 0 1280x800x24")
          client.wait_until_succeeds("DISPLAY=:1 xdotool getmouselocation")
          client.succeed(
              "systemd-run --unit=rdp --setenv=DISPLAY=:1 --setenv=HOME=/root "
              f"xfreerdp /v:machine /u:codgi /p:{PASSWORD} /cert:ignore /size:1280x800"
          )
          client.sleep(25)
          client.succeed("DISPLAY=:1 import -window root /tmp/greeter.png")
          client.copy_from_machine("/tmp/greeter.png")
          client.succeed("DISPLAY=:1 xdotool key Return")
          client.sleep(4)
          client.succeed(f"DISPLAY=:1 xdotool type --delay 100 {PASSWORD}", "DISPLAY=:1 xdotool key Return")
          machine.wait_until_succeeds(
              codgi("systemctl --user is-active gnome-remote-desktop-handover.service"), timeout=60
          )
          client.sleep(15)
          client.succeed("DISPLAY=:1 import -window root /tmp/joined.png")
          client.copy_from_machine("/tmp/joined.png")
          assert desktops() == before, f"{before} became {desktops()}"
          client.succeed("systemctl is-active rdp.service", "systemctl stop rdp.service")
          client.sleep(5)
          assert desktops() == before, "the desktop ended with the connection"
          assert machine.succeed(BROKER) == broker, "the broker was started again"

      with subtest("a login at the machine takes the place of that desktop, which comes back after it"):
          machine.send_key("ret")
          machine.sleep(4)
          machine.send_chars(PASSWORD + "\n", delay=0.1)
          machine.sleep(8)
          machine.screenshot("asks_to_stop_the_other")
          machine.send_key("tab")
          machine.sleep(1)
          machine.send_key("ret")
          machine.sleep(30) # The other desktop has tried to come back by now.
          machine.screenshot("logged_in_at_the_machine")
          assert [d.split()[1] for d in desktops()] == ["seat0"], desktops()
          machine.succeed("loginctl show-session $(loginctl show-seat seat0 -P ActiveSession) -P Name | grep -x codgi")
          machine.succeed(BROKER)
          # A switch that starts the unit now does not fail, and the unit waits for the end of this desktop.
          machine.succeed(
              "systemctl stop gnome-headless-session@codgi",
              "/run/current-system/bin/switch-to-configuration test >&2",
              "systemctl is-active gnome-headless-session@codgi",
          )
          assert [d.split()[1] for d in desktops()] == ["seat0"], desktops()
          # A process that outlives the login keeps its session, which must not stand in the way.
          session = desktops()[0].split()[0]
          machine.succeed(
              f"systemd-run --unit=leftover --expand-environment=no sh -c 'echo $$ > /sys/fs/cgroup/user.slice/user-1000.slice/session-{session}.scope/cgroup.procs; exec /run/current-system/sw/bin/sleep infinity'"
          )
          machine.succeed(codgi("gnome-session-quit --logout --no-prompt"))
          comes_back()
          machine.succeed(f"loginctl show-session {session} -P State | grep -x closing", "systemctl stop leftover")
          assert len(desktops()) == 1, desktops()

      with subtest("a new kernel waits for the agent, and the agent comes back after it"):
          machine.succeed(
              "mkdir -p /nix/var/nix/profiles /root/next",
              "touch /root/new && ln -s /root/new /root/next/kernel",
              "ln -s $(readlink /run/booted-system/initrd) /root/next/initrd",
              "ln -s $(readlink /run/booted-system/kernel-modules) /root/next/kernel-modules",
              "ln -sfn /root/next /nix/var/nix/profiles/system",
          )
          # Something that takes connections in Herdr's place and never answers.
          machine.succeed(codgi("systemctl --user stop herdr; mkdir -p ~/.config/herdr; rm -f ~/.config/herdr/herdr.sock"))
          machine.succeed("systemd-run --unit=silent --uid=codgi nc -lkU /home/codgi/.config/herdr/herdr.sock")
          machine.wait_for_file("/home/codgi/.config/herdr/herdr.sock")
          machine.succeed("date -s 04:40")
          machine.fail("timeout 50 systemctl start restart-when-idle.service")
          machine.succeed("systemctl is-failed restart-when-idle.service", "systemctl stop silent", "rm /home/codgi/.config/herdr/herdr.sock")

          # At the very first boot, Home Manager may write its units after systemd has looked for them.
          machine.succeed(codgi("systemctl --user daemon-reload && systemctl --user start herdr"))
          machine.wait_until_succeeds(codgi("herdr agent list"), timeout=30)
          machine.succeed(codgi("herdr workspace create --cwd ~ --label made-up"))
          machine.succeed(codgi("herdr pane run $(herdr pane list | jq -r '.result.panes[0].pane_id') omp"))
          machine.wait_until_succeeds(codgi("herdr agent list | grep '\"working\"'"), timeout=30)

          machine.succeed("date -s 12:00")
          machine.fail("systemctl start restart-when-idle.service")
          machine.succeed("date -s 06:29:30")
          machine.fail("systemctl start restart-when-idle.service")
          machine.succeed("date -s 04:40", "systemctl start --no-block restart-when-idle.service")
          machine.sleep(200) # Longer than it waits when nobody works.
          machine.succeed("test \"$(systemctl show restart-when-idle -P ActiveState)\" = activating")
          machine.succeed("touch /home/codgi/finish && chown codgi /home/codgi/finish")
          # The shell of the test comes back when the machine has started again.
          machine.connected = False
          machine.connect()

      with subtest("everything is there again"):
          comes_back()
          assert machine.succeed(codgi("timeout 20 secret-tool lookup what token")) == "made-up"
          machine.wait_until_succeeds("grep -x -- --resume=made-up /home/codgi/omp.log", timeout=60)
    '';
  };
}
