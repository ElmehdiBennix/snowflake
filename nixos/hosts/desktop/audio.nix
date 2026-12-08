# Desktop audio workarounds for the Realtek ALC1200A codec.
{ pkgs, ... }:

{
  # Realtek ALC1200A reports the front headphone jack as plugged, and the default
  # "Auto-Mute Mode" then disables the rear green Line Out pin, silencing the
  # speakers. Keep both outputs active.
  systemd.services.alsa-disable-automute = {
    description = "Disable HDA auto-mute so the rear Line Out stays active";
    wantedBy = [ "sound.target" ];
    after = [ "sound.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.alsa-utils}/bin/amixer -c Generic sset 'Auto-Mute Mode' Disabled";
    };
  };
}
