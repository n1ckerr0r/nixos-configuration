{ pkgs, ... }:

let
  # The bundled Codex voice helper uses an upstream, statically linked ALSA.
  # NixOS's 49-pipewire-modules.conf relies on a Nix-specific `libs` extension
  # which that copy cannot parse, so give the helper an otherwise standard ALSA
  # data tree that loads PipeWire by name from ALSA_PLUGIN_DIR instead.
  codexAlsaConfig = pkgs.runCommand "codex-alsa-config" { } ''
    cp -R ${pkgs.alsa-lib}/share/alsa "$out"
    chmod u+w "$out" "$out/alsa.conf"
    substituteInPlace "$out/alsa.conf" \
      --replace-fail '"/etc/alsa/conf.d"' "\"$out/conf.d\""
    mkdir "$out/conf.d"
    ln -s ${pkgs.pipewire}/share/alsa/alsa.conf.d/50-pipewire.conf "$out/conf.d/50-pipewire.conf"
    ln -s ${pkgs.pipewire}/share/alsa/alsa.conf.d/99-pipewire-default.conf "$out/conf.d/99-pipewire-default.conf"
  '';
in
{
  # Codex's statically linked Linux voice helper only searches conventional
  # FHS locations for ALSA plugins. Expose PipeWire's ALSA bridge there so the
  # helper can open the default microphone and speaker on NixOS.
  systemd.tmpfiles.rules = [
    "d /usr/lib 0755 root root -"
    "d /usr/share 0755 root root -"
    "L+ /usr/lib/alsa-lib - - - - ${pkgs.pipewire}/lib/alsa-lib"
    "L+ /usr/share/alsa - - - - ${codexAlsaConfig}"
  ];

  # Allow real-time scheduling, which PipeWire needs for low-latency audio.
  security.rtkit.enable = true;

  # Enable PipeWire as the primary audio server.
  services.pipewire = {
    # Start PipeWire.
    enable = true;

    # Enable ALSA compatibility.
    alsa.enable = true;

    # Enable 32-bit ALSA support for older or proprietary applications.
    alsa.support32Bit = true;

    # Enable a PulseAudio-compatible server on top of PipeWire.
    pulse.enable = true;

    wireplumber = {
      enable = true;

      # Favor high-quality A2DP on connect. This avoids the common Bluetooth
      # startup path where headphones briefly come up in a low-quality headset
      # profile before audio stabilizes.
      extraConfig."10-bluetooth-quality" = {
        "wireplumber.settings" = {
          "bluetooth.autoswitch-to-headset-profile" = false;
        };

        "monitor.bluez.properties" = {
          "bluez5.roles" = [
            "a2dp_sink"
            "a2dp_source"
            "bap_sink"
            "bap_source"
          ];
          "bluez5.codecs" = [
            "sbc"
            "sbc_xq"
            "aac"
            "ldac"
          ];
          "bluez5.enable-sbc-xq" = true;
          "bluez5.a2dp.ldac.quality" = "hq";
        };
      };
    };
  };
}
